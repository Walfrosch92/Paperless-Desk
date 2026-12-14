import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../api/paperless_client.dart';
import 'documents.dart';
import 'metadata.dart';
import 'session.dart';

enum UploadPhase { waiting, uploading, processing, done, failed }

class UploadItem {
  final int id;
  final String path;
  final UploadMeta meta;
  final UploadPhase phase;
  final double progress;
  final String? message;
  final ApiException? error;
  final int? documentId;

  const UploadItem({
    required this.id,
    required this.path,
    required this.meta,
    this.phase = UploadPhase.waiting,
    this.progress = 0,
    this.message,
    this.error,
    this.documentId,
  });

  String get name => path.split(Platform.pathSeparator).last;
  bool get finished => phase == UploadPhase.done || phase == UploadPhase.failed;

  UploadItem copyWith({
    UploadPhase? phase,
    double? progress,
    String? message,
    ApiException? error,
    int? documentId,
  }) => UploadItem(
    id: id,
    path: path,
    meta: meta,
    phase: phase ?? this.phase,
    progress: progress ?? this.progress,
    message: message ?? this.message,
    error: error ?? this.error,
    documentId: documentId ?? this.documentId,
  );
}

/// Warteschlange: Dateien werden nacheinander hochgeladen, danach wird die
/// Verarbeitung in Paperless verfolgt (Task-Status), bis das Dokument fertig
/// ist oder ein Fehler (z. B. Duplikat) gemeldet wird.
class UploadQueue extends Notifier<List<UploadItem>> {
  int _nextId = 1;
  bool _pumping = false;

  @override
  List<UploadItem> build() => const [];

  /// Gibt die Anzahl der angenommenen Dateien zurück (Ordner werden
  /// übersprungen).
  int add(Iterable<String> paths, [UploadMeta meta = const UploadMeta()]) {
    final files = paths
        .where((p) => FileSystemEntity.typeSync(p) == FileSystemEntityType.file)
        .toList();
    if (files.isEmpty) return 0;
    state = [
      ...state,
      for (final p in files) UploadItem(id: _nextId++, path: p, meta: meta),
    ];
    _pump();
    return files.length;
  }

  void retry(int id) {
    _update(id, (i) => UploadItem(id: i.id, path: i.path, meta: i.meta));
    _pump();
  }

  void clearFinished() => state = state.where((i) => !i.finished).toList();

  void _update(int id, UploadItem Function(UploadItem) f) {
    state = [for (final i in state) i.id == id ? f(i) : i];
  }

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (true) {
        final next = state
            .where((i) => i.phase == UploadPhase.waiting)
            .firstOrNull;
        if (next == null) break;
        await _upload(next);
      }
    } finally {
      _pumping = false;
    }
  }

  Future<void> _upload(UploadItem item) async {
    final client = ref.read(clientProvider);
    _update(
      item.id,
      (i) => i.copyWith(phase: UploadPhase.uploading, progress: 0),
    );
    try {
      final taskId = await client.upload(
        File(item.path),
        item.meta,
        onProgress: (sent, total) {
          if (total > 0) {
            _update(item.id, (i) => i.copyWith(progress: sent / total));
          }
        },
      );
      _update(
        item.id,
        (i) => i.copyWith(phase: UploadPhase.processing, progress: 1),
      );
      _tasks[taskId] = item.id;
      unawaited(_follow(item.id, taskId));
    } on ApiException catch (e) {
      _update(item.id, (i) => i.copyWith(phase: UploadPhase.failed, error: e));
    }
  }

  /// Task-ID → Upload-ID (für Meldungen über die Live-Verbindung).
  final _tasks = <String, int>{};

  /// Meldung der Live-Verbindung (WebSocket). Liefert true, wenn der Task zu
  /// einem eigenen Upload gehört.
  bool liveUpdate({
    required String taskId,
    required String status,
    int? documentId,
    String? message,
  }) {
    final id = _tasks[taskId];
    if (id == null) return false;
    final item = state.where((i) => i.id == id).firstOrNull;
    if (item == null || item.finished) return true;
    final st = status.toUpperCase();
    if (st == 'SUCCESS' && documentId != null) {
      _update(id, (i) => i.copyWith(phase: UploadPhase.done, documentId: documentId));
      ref.invalidate(documentListProvider);
      ref.invalidate(inboxCountProvider);
    } else if (st == 'FAILED' || st == 'FAILURE') {
      _update(id, (i) => i.copyWith(phase: UploadPhase.failed, message: _cleanResult(message)));
    }
    return true;
  }

  /// Verarbeitung verfolgen – höchstens 15 Minuten.
  Future<void> _follow(int id, String taskId) async {
    final client = ref.read(clientProvider);
    final deadline = DateTime.now().add(const Duration(minutes: 15));
    var delay = const Duration(seconds: 1);
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(delay);
      if (delay < const Duration(seconds: 4)) delay *= 2;
      final cur = state.where((i) => i.id == id).firstOrNull;
      if (cur == null || cur.finished) return; // entfernt oder per Live-Meldung fertig
      TaskStatus? s;
      try {
        s = await client.task(taskId);
      } catch (_) {
        continue;
      }
      if (s == null) continue;
      if (s.state == TaskState.success) {
        _update(
          id,
          (i) => i.copyWith(phase: UploadPhase.done, documentId: s!.documentId),
        );
        ref.invalidate(documentListProvider);
        ref.invalidate(inboxCountProvider);
        return;
      }
      if (s.state == TaskState.failure) {
        _update(
          id,
          (i) => i.copyWith(
            phase: UploadPhase.failed,
            message: _cleanResult(s!.result),
          ),
        );
        return;
      }
    }
    // Zeitüberschreitung: kein Fehler – Paperless arbeitet evtl. noch.
    _update(id, (i) => i.copyWith(phase: UploadPhase.done));
  }

  /// „file.pdf: Not consuming file.pdf: It is a duplicate of X (#12).“ →
  /// „It is a duplicate of X (#12).“
  static String? _cleanResult(String? r) {
    if (r == null) return null;
    final idx = r.lastIndexOf(': ');
    return idx >= 0 && idx < r.length - 2 ? r.substring(idx + 2) : r;
  }
}

final uploadQueueProvider = NotifierProvider<UploadQueue, List<UploadItem>>(
  UploadQueue.new,
);
