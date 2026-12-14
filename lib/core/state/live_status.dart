import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'documents.dart';
import 'metadata.dart';
import 'server.dart';
import 'session.dart';
import 'upload_queue.dart';

/// Ein Dokument, das nicht aus diesem Programm kam (Mail, Ordner, Web …),
/// ist fertig verarbeitet.
class ForeignDocument {
  final int documentId;
  final String name;
  const ForeignDocument(this.documentId, this.name);
}

/// Live-Verbindung zu Paperless (/ws/status/) wie in der Weboberfläche.
/// Meldet den Verarbeitungsstand sofort. Lehnt der Server die Verbindung ab
/// (z. B. weil er nur Sitzungs-Cookies akzeptiert), bleibt es beim Abfragen.
class LiveStatus extends Notifier<bool> {
  WebSocket? _ws;
  Timer? _retry;
  var _attempt = 0;
  final _foreign = StreamController<ForeignDocument>.broadcast();

  /// Fertige Dokumente aus anderen Quellen.
  Stream<ForeignDocument> get foreignDocuments => _foreign.stream;

  @override
  bool build() {
    ref.onDispose(() {
      _retry?.cancel();
      _ws?.close();
      _foreign.close();
    });
    final s = ref.watch(sessionProvider).value;
    if (s is Connected) Future.microtask(_connect);
    return false;
  }

  Future<void> _connect() async {
    final s = ref.read(sessionProvider).value;
    if (s is! Connected) return;
    final client = s.client;
    final base = Uri.parse(client.baseUrl);
    final ws = base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '${base.path.replaceAll(RegExp(r'/$'), '')}/ws/status/',
    );
    try {
      final socket = await WebSocket.connect(
        ws.toString(),
        headers: {'Authorization': 'Token ${client.token}'},
      ).timeout(const Duration(seconds: 8));
      _ws = socket;
      _attempt = 0;
      state = true;
      socket.listen(
        _onMessage,
        onDone: _closed,
        onError: (_) => _closed(),
        cancelOnError: true,
      );
    } catch (_) {
      _closed();
    }
  }

  void _closed() {
    _ws = null;
    state = false;
    // Seltener erneut versuchen, wenn der Server dauerhaft ablehnt.
    _attempt++;
    if (_attempt > 6) return;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: 5 * _attempt * _attempt), _connect);
  }

  void _onMessage(dynamic raw) {
    if (raw is! String) return;
    Map<String, dynamic> msg;
    try {
      msg = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return;
    }
    final type = msg['type'] as String?;
    // Ältere Server schicken die Daten direkt, neuere als {type, data}.
    final data = msg['data'] is Map ? Map<String, dynamic>.from(msg['data'] as Map) : msg;

    if (type == 'document_updated' || type == 'documents_deleted') {
      ref.invalidate(documentListProvider);
      ref.invalidate(inboxCountProvider);
      return;
    }
    if (type != null && type != 'status_update') return;

    final taskId = data['task_id'] as String?;
    final status = '${data['status'] ?? ''}';
    final docId = data['document_id'] is int ? data['document_id'] as int : null;
    if (taskId == null) return;

    final own = ref.read(uploadQueueProvider.notifier).liveUpdate(
          taskId: taskId,
          status: status,
          documentId: docId,
          message: data['message'] as String?,
        );
    final st = status.toUpperCase();
    if (st == 'SUCCESS' || st == 'FAILED') {
      ref.invalidate(tasksProvider);
      if (!own) {
        ref.invalidate(documentListProvider);
        ref.invalidate(inboxCountProvider);
        if (st == 'SUCCESS' && docId != null) {
          _foreign.add(ForeignDocument(docId, '${data['filename'] ?? ''}'));
        }
      }
    }
  }
}

final liveStatusProvider = NotifierProvider<LiveStatus, bool>(LiveStatus.new);
