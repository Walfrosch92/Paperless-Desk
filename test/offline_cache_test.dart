import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:paperless_desk/core/storage/offline_cache.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _FakePaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _FakePaths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

OfflineDoc _doc(int id, {bool pinned = false, int ageSec = 0}) => OfflineDoc(
      id: id,
      title: 'Dok $id',
      subtitle: '',
      isPdf: true,
      modified: 'm$id',
      pinned: pinned,
      savedAt: DateTime(2026).add(Duration(seconds: 1000 - ageSec)),
    );

void main() {
  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('offline');
    PathProviderPlatform.instance = _FakePaths(tmp.path);
  });
  tearDown(() => tmp.delete(recursive: true));

  test('Höchstens 20 automatisch gemerkte, markierte bleiben', () async {
    final c = await OfflineCache.forServer('https://a.example', test: true);
    await c.put(_doc(999, pinned: true, ageSec: 900), Uint8List(10));
    for (var i = 0; i < 25; i++) {
      await c.put(_doc(i, ageSec: 500 - i), Uint8List(10));
    }
    final docs = await c.list();
    expect(docs.where((d) => !d.pinned).length, OfflineCache.maxRecent);
    expect(docs.any((d) => d.id == 999), isTrue);
    expect(docs.any((d) => d.id == 0), isFalse); // ältestes entfernt
    expect(await c.bytes(0), isNull);
  });

  test('Zu große Dateien nur, wenn markiert', () async {
    final c = await OfflineCache.forServer('https://b.example', test: true);
    final big = Uint8List(OfflineCache.maxAutoFileBytes + 1);
    expect(await c.put(_doc(1), big), isFalse);
    expect(await c.put(_doc(2, pinned: true), big), isTrue);
  });

  test('Gesamtgröße begrenzt', () async {
    final c = await OfflineCache.forServer('https://c.example', test: true);
    final chunk = Uint8List(45 * 1024 * 1024);
    for (var i = 0; i < 8; i++) {
      await c.put(_doc(i, ageSec: 100 - i), chunk);
    }
    expect(await c.totalBytes(), lessThanOrEqualTo(OfflineCache.maxRecentBytes + 1024 * 1024));
    expect((await c.list()).length, 6); // 6 × 45 MB ≤ 300 MB
  });
}
