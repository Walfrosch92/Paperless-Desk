import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../api/paperless_client.dart';
import 'session.dart';

class ChatMessage {
  final bool fromUser;
  final String text;
  final List<ChatReference> references;
  final bool streaming;
  final ApiException? error;

  const ChatMessage({
    required this.fromUser,
    required this.text,
    this.references = const [],
    this.streaming = false,
    this.error,
  });

  ChatMessage copyWith({
    String? text,
    List<ChatReference>? references,
    bool? streaming,
    ApiException? error,
  }) => ChatMessage(
    fromUser: fromUser,
    text: text ?? this.text,
    references: references ?? this.references,
    streaming: streaming ?? this.streaming,
    error: error ?? this.error,
  );
}

/// Verlauf eines Chats. [scope] = Dokument-ID, 0 = ganzes Archiv.
///
/// Paperless beantwortet jede Frage einzeln (kein Gesprächsgedächtnis auf
/// dem Server) – der Verlauf ist nur zum Nachlesen und bleibt bis zum
/// Beenden der App erhalten.
class ChatNotifier extends Notifier<List<ChatMessage>> {
  ChatNotifier(this.scope);
  final int scope;

  CancelToken? _cancel;

  @override
  List<ChatMessage> build() {
    ref.onDispose(() => _cancel?.cancel());
    return const [];
  }

  bool get busy => state.isNotEmpty && state.last.streaming;

  Future<void> send(String question) async {
    final q = question.trim();
    if (q.isEmpty || busy) return;
    state = [
      ...state,
      ChatMessage(fromUser: true, text: q),
      const ChatMessage(fromUser: false, text: '', streaming: true),
    ];
    final cancel = _cancel = CancelToken();
    try {
      await for (final chunk
          in ref
              .read(clientProvider)
              .chat(
                q.length > 4000 ? q.substring(0, 4000) : q,
                documentId: scope == 0 ? null : scope,
                cancel: cancel,
              )) {
        _updateLast(
          (m) => m.copyWith(
            text: chunk.text,
            references: chunk.references,
            streaming: !chunk.done,
          ),
        );
      }
      _updateLast((m) => m.copyWith(streaming: false));
    } catch (e) {
      if (cancel.isCancelled) {
        _updateLast((m) => m.copyWith(streaming: false));
        return;
      }
      _updateLast(
        (m) => m.copyWith(streaming: false, error: ApiException.from(e)),
      );
    }
  }

  void stop() {
    _cancel?.cancel();
    _updateLast((m) => m.copyWith(streaming: false));
  }

  void clear() {
    _cancel?.cancel();
    state = const [];
  }

  void _updateLast(ChatMessage Function(ChatMessage) f) {
    if (state.isEmpty) return;
    state = [...state.sublist(0, state.length - 1), f(state.last)];
  }
}

final chatProvider =
    NotifierProvider.family<ChatNotifier, List<ChatMessage>, int>(
      ChatNotifier.new,
    );

/// Ist die Paperless-KI auf dem Server eingeschaltet?
final aiEnabledProvider = Provider<bool>(
  (ref) => ref.watch(clientProvider).info.aiEnabled,
);
