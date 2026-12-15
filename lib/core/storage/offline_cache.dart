import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Ein offline gespeichertes Dokument (Vorschau-Datei + ein paar Angaben).
class OfflineDoc {
  final int id;
  final String title;
  final String subtitle;
  final bool isPdf;
  final String? modified;
  final bool pinned;
  final DateTime savedAt;

  const OfflineDoc({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.isPdf,
    required this.modified,
    required this.pinned,
    required this.savedAt,
  });

  OfflineDoc copyWith({bool? pinned}) => OfflineDoc(
        id: id,
        title: title,
        subtitle: subtitle,
        isPdf: isPdf,
        modified: modified,
        pinned: pinned ?? this.pinned,
        savedAt: savedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'pdf': isPdf,
        'modified': modified,
        'pinned': pinned,
        'saved': savedAt.toIso8601String(),
      };

  static OfflineDoc fromJson(Map<String, dynamic> j) => OfflineDoc(
        id: j['id'] as int,
        title: '${j['title'] ?? ''}',
        subtitle: '${j['subtitle'] ?? ''}',
        isPdf: j['pdf'] == true,
        modified: j['modified'] as String?,
        pinned: j['pinned'] == true,
        savedAt: DateTime.tryParse('${j['saved']}') ?? DateTime.now(),
      );
}

/// Zuletzt geöffnete und markierte Dokumente für unterwegs.
///
/// Ablage: Application Support/offline/<Server>/ – je Server getrennt, nur
/// für den Benutzer lesbar. Unmarkierte Dokumente: höchstens [maxRecent],
/// die ältesten fallen heraus.
class OfflineCache {
  OfflineCache._(this._dir);
  final Directory _dir;

  static const maxRecent = 20;

  static Future<OfflineCache> forServer(String serverUrl, {bool test = false}) async {
    final base = await getApplicationSupportDirectory();
    final key = base64Url.encode(utf8.encode(serverUrl)).replaceAll('=', '');
    final dir = Directory('${base.path}/${test ? 'offline-test' : 'offline'}/$key');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
      if (!Platform.isWindows) await Process.run('chmod', ['700', dir.parent.path]);
    }
    return OfflineCache._(dir);
  }

  File get _index => File('${_dir.path}/index.json');
  File _file(int id) => File('${_dir.path}/$id.bin');

  Future<List<OfflineDoc>> list() async {
    try {
      if (!await _index.exists()) return [];
      final j = jsonDecode(await _index.readAsString()) as List;
      final docs = [for (final e in j) OfflineDoc.fromJson(e as Map<String, dynamic>)];
      docs.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return docs;
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<OfflineDoc> docs) =>
      _index.writeAsString(jsonEncode([for (final d in docs) d.toJson()]), flush: true);

  Future<OfflineDoc?> get(int id) async =>
      (await list()).where((d) => d.id == id).firstOrNull;

  /// Schon aktuell gespeichert? Dann muss nichts geladen werden.
  Future<bool> isCurrent(int id, String? modified) async {
    final d = await get(id);
    return d != null && d.modified == modified && await _file(id).exists();
  }

  Future<Uint8List?> bytes(int id) async {
    final f = _file(id);
    return await f.exists() ? f.readAsBytes() : null;
  }

  Future<void> put(OfflineDoc doc, Uint8List data) async {
    await _file(doc.id).writeAsBytes(data, flush: true);
    final docs = (await list()).where((d) => d.id != doc.id).toList();
    final old = (await get(doc.id));
    docs.insert(0, old == null ? doc : doc.copyWith(pinned: old.pinned));
    // Unmarkierte über dem Limit entfernen (älteste zuerst).
    final recent = docs.where((d) => !d.pinned).toList();
    for (final d in recent.skip(maxRecent)) {
      docs.remove(d);
      final f = _file(d.id);
      if (await f.exists()) await f.delete();
    }
    await _write(docs);
  }

  Future<void> setPinned(int id, bool pinned) async {
    final docs = await list();
    await _write([for (final d in docs) d.id == id ? d.copyWith(pinned: pinned) : d]);
  }

  Future<void> remove(int id) async {
    await _write((await list()).where((d) => d.id != id).toList());
    final f = _file(id);
    if (await f.exists()) await f.delete();
  }

  Future<void> clear() async {
    if (await _dir.exists()) await _dir.delete(recursive: true);
    await _dir.create(recursive: true);
  }
}
