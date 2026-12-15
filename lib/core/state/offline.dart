import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../storage/offline_cache.dart';
import 'metadata.dart';
import 'session.dart';

/// Offline lesen ein/aus.
class OfflineEnabledNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(configProvider).offlineEnabled;
  Future<void> set(bool v) async {
    await ref.read(configProvider).setOfflineEnabled(v);
    state = v;
  }
}

final offlineEnabledProvider =
    NotifierProvider<OfflineEnabledNotifier, bool>(OfflineEnabledNotifier.new);

/// Ablage des aktuellen Servers (auch ohne Verbindung verfügbar).
final offlineCacheProvider = FutureProvider<OfflineCache?>((ref) async {
  ref.watch(sessionProvider);
  final config = ref.read(configProvider);
  final url = config.serverUrl;
  if (url == null) return null;
  return OfflineCache.forServer(url, test: config.isTest);
});

final offlineDocsProvider = FutureProvider<List<OfflineDoc>>((ref) async {
  final cache = await ref.watch(offlineCacheProvider.future);
  return cache == null ? const [] : cache.list();
});

/// Schon offline vorhanden (und markiert?) – für das Menü.
final offlineDocProvider = FutureProvider.family<OfflineDoc?, int>((ref, id) async {
  final docs = await ref.watch(offlineDocsProvider.future);
  return docs.where((d) => d.id == id).firstOrNull;
});

/// Speichert Dokumente offline. Über [offlineSaverProvider] aus Widgets nutzbar.
class OfflineSaver {
  OfflineSaver(this._ref);
  final Ref _ref;

  String _subtitle(Document d) {
    final meta = _ref.read(metaProvider);
    final c = d.created;
    return [
      if (d.correspondent != null) meta.correspondents[d.correspondent]?.name,
      if (c != null)
        '${c.day.toString().padLeft(2, '0')}.${c.month.toString().padLeft(2, '0')}.${c.year}',
    ].whereType<String>().join(' · ');
  }

  /// Ablegen (nur, wenn noch nicht aktuell vorhanden). [pin]: dauerhaft behalten.
  Future<void> save(Document d, {bool? pin}) async {
    if (!offlineSupported(d)) return;
    final cache = await _ref.read(offlineCacheProvider.future);
    if (cache == null) return;
    final modified = d.modified?.toIso8601String();
    if (!await cache.isCurrent(d.id, modified)) {
      final bytes = await _ref.read(clientProvider).previewBytes(d.id);
      if (bytes.isEmpty) return;
      await cache.put(
        OfflineDoc(
          id: d.id,
          title: d.title,
          subtitle: _subtitle(d),
          isPdf: d.isPdfPreview,
          modified: modified,
          pinned: pin ?? false,
          savedAt: DateTime.now(),
        ),
        bytes,
      );
    }
    if (pin != null) await cache.setPinned(d.id, pin);
    _ref.invalidate(offlineDocsProvider);
  }

  /// Beim Öffnen still im Hintergrund merken (wenn eingeschaltet).
  void remember(Document d) {
    if (!_ref.read(offlineEnabledProvider)) return;
    save(d).catchError((_) {});
  }

  Future<void> clear() async {
    final cache = await _ref.read(offlineCacheProvider.future);
    await cache?.clear();
    _ref.invalidate(offlineDocsProvider);
  }
}

final offlineSaverProvider = Provider<OfflineSaver>(OfflineSaver.new);

bool offlineSupported(Document d) => d.isPdfPreview || d.isImage;
