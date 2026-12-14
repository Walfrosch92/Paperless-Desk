import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/state/chat.dart';
import '../../core/state/documents.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';

/// Fokus des Eingabefelds im Archiv-Chat (⌘/Strg+J).
final archiveChatFocus = FocusNode(debugLabel: 'archiveChat');

/// KI-Chat (Paperless-KI, ab Paperless-ngx 3.0).
/// [documentId] null → Fragen an das ganze Archiv.
class ChatPanel extends ConsumerStatefulWidget {
  final int? documentId;

  /// Kompakte Darstellung im Inspektor (schmal).
  final bool compact;

  const ChatPanel({super.key, this.documentId, this.compact = false});

  @override
  ConsumerState<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends ConsumerState<ChatPanel> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final FocusNode _focus =
      widget.documentId == null ? archiveChatFocus : FocusNode();

  int get _scope => widget.documentId ?? 0;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    if (widget.documentId != null) _focus.dispose();
    super.dispose();
  }

  void _send([String? text]) {
    final q = (text ?? _input.text).trim();
    if (q.isEmpty) return;
    _input.clear();
    ref.read(chatProvider(_scope).notifier).send(q);
    _focus.requestFocus();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 160), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final messages = ref.watch(chatProvider(_scope));
    final busy = messages.isNotEmpty && messages.last.streaming;
    ref.listen(chatProvider(_scope), (_, _) => _scrollToEnd());

    final examples = widget.documentId == null
        ? [s.chatExample1, s.chatExample2, s.chatExample3]
        : [s.chatDocExample1, s.chatDocExample2, s.chatDocExample3];

    final pad = widget.compact ? 12.0 : 24.0;
    final list = messages.isEmpty
        ? _Intro(
            compact: widget.compact,
            title: widget.documentId == null ? s.askArchive : s.askDocument,
            message: widget.documentId == null ? s.askArchiveSub : s.askDocumentSub,
            examples: examples,
            onExample: _send,
          )
        : ListView.builder(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(pad, 16, pad, 16),
            itemCount: messages.length,
            itemBuilder: (_, i) => _Bubble(
              message: messages[i],
              compact: widget.compact,
              linkDocuments: widget.documentId == null,
            ),
          );

    final inputBox = Container(
      padding: EdgeInsets.fromLTRB(pad, 10, pad, widget.compact ? 12 : 18),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: surfaces.hairline)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Focus(
              onKeyEvent: (_, e) {
                // Enter sendet, Umschalt+Enter macht eine neue Zeile.
                if (e is KeyDownEvent &&
                    e.logicalKey == LogicalKeyboardKey.enter &&
                    !HardwareKeyboard.instance.isShiftPressed) {
                  if (!busy) _send();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _input,
                focusNode: _focus,
                autofocus: widget.documentId == null,
                minLines: 1,
                maxLines: 6,
                maxLength: 4000,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: widget.documentId == null ? s.chatHintArchive : s.chatHintDocument,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 38,
            child: busy
                ? IconButton.filledTonal(
                    tooltip: s.stop,
                    onPressed: () => ref.read(chatProvider(_scope).notifier).stop(),
                    icon: const Icon(Icons.stop_rounded, size: 20),
                  )
                : ListenableBuilder(
                    listenable: _input,
                    builder: (_, _) => IconButton.filled(
                      tooltip: s.send,
                      onPressed: _input.text.trim().isEmpty ? null : _send,
                      icon: const Icon(Icons.arrow_upward, size: 20),
                    ),
                  ),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.info_outline, size: 12, color: surfaces.muted),
          const SizedBox(width: 4),
          Expanded(
            child: Text(s.chatDisclaimer,
                style: TextStyle(fontSize: 11, color: surfaces.muted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ),
          if (messages.isNotEmpty && !busy)
            TextButton(
              onPressed: () => ref.read(chatProvider(_scope).notifier).clear(),
              style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: 12)),
              child: Text(s.newChat),
            ),
        ]),
      ]),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: list),
      inputBox,
    ]);
  }
}

class _Intro extends StatelessWidget {
  final bool compact;
  final String title;
  final String message;
  final List<String> examples;
  final ValueChanged<String> onExample;

  const _Intro({
    required this.compact,
    required this.title,
    required this.message,
    required this.examples,
    required this.onExample,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final surfaces = Surfaces.of(context);
    final t = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(compact ? 16 : 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: compact ? 40 : 56,
              height: compact ? 40 : 56,
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(compact ? 12 : 16),
              ),
              child: Icon(Icons.auto_awesome, color: scheme.accentText, size: compact ? 20 : 28),
            ),
            const SizedBox(height: 14),
            Text(title,
                style: compact ? t.titleSmall : t.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(message,
                style: t.bodyMedium?.copyWith(color: surfaces.muted),
                textAlign: TextAlign.center),
            const SizedBox(height: 18),
            for (final e in examples)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => onExample(e),
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 13)),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Bubble extends ConsumerWidget {
  final ChatMessage message;
  final bool compact;
  final bool linkDocuments;

  const _Bubble({required this.message, required this.compact, required this.linkDocuments});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    final surfaces = Surfaces.of(context);
    final m = message;

    if (m.fromUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: EdgeInsets.only(left: compact ? 24 : 80, bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: surfaces.selection,
            borderRadius: BorderRadius.circular(14).copyWith(bottomRight: const Radius.circular(4)),
          ),
          child: SelectableText(m.text,
              style: TextStyle(fontSize: 13.5, color: surfaces.selectionText)),
        ),
      );
    }

    final Widget body;
    if (m.error != null) {
      body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, size: 18, color: scheme.error),
        const SizedBox(width: 8),
        Expanded(
          child: SelectableText(errorText(s, m.error!),
              style: TextStyle(color: scheme.error, fontSize: 13)),
        ),
      ]);
    } else if (m.text.isEmpty && m.streaming) {
      body = const _Typing();
    } else {
      body = SelectableText.rich(
        TextSpan(children: [
          ...renderMarkdownLite(m.text, Theme.of(context)),
          if (m.streaming)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                width: 7,
                height: 14,
                margin: const EdgeInsets.only(left: 2),
                color: scheme.accentText,
              ),
            ),
        ]),
        style: const TextStyle(fontSize: 13.5, height: 1.5),
      );
    }

    return Padding(
      padding: EdgeInsets.only(right: compact ? 0 : 60, bottom: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!compact) ...[
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.auto_awesome, size: 15, color: scheme.accentText),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            body,
            if (m.references.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(s.sources.toUpperCase(), style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final r in m.references)
                  _SourceChip(reference: r, link: linkDocuments),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _SourceChip extends ConsumerWidget {
  final ChatReference reference;
  final bool link;
  const _SourceChip({required this.reference, required this.link});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = Surfaces.of(context);
    return Tooltip(
      message: link ? context.s.openDocument : '',
      child: Material(
        color: surfaces.list,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: surfaces.hairline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: link
              ? () {
                  ref.read(sidebarProvider.notifier).select(const AllItem());
                  ref.read(selectionProvider.notifier).only(reference.id);
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              DocThumb(reference.id, width: 20, height: 26, radius: 3),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(reference.title.isEmpty ? '#${reference.id}' : reference.title,
                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();
  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Surfaces.of(context).muted;
    return SizedBox(
      height: 20,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(
                    alpha: 0.3 + 0.7 * (((_c.value * 3 - i) % 3) < 1 ? 1 - ((_c.value * 3 - i) % 1) : 0)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Sehr kleiner Markdown-Leser für KI-Antworten: Überschriften (#),
/// Aufzählungen (-, *, 1.), **fett**, *kursiv* und `Code`.
List<InlineSpan> renderMarkdownLite(String text, ThemeData theme) {
  final spans = <InlineSpan>[];
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    TextStyle? style;
    final heading = RegExp(r'^#{1,6}\s+').firstMatch(line);
    if (heading != null) {
      line = line.substring(heading.end);
      style = const TextStyle(fontWeight: FontWeight.w700);
    }
    final bullet = RegExp(r'^(\s*)([-*•])\s+').firstMatch(line);
    if (bullet != null) {
      line = '${bullet.group(1)}•  ${line.substring(bullet.end)}';
    }
    spans.addAll(_inline(line, style, theme));
    if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
  }
  return spans;
}

List<InlineSpan> _inline(String line, TextStyle? base, ThemeData theme) {
  final out = <InlineSpan>[];
  final re = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`|(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])');
  var pos = 0;
  for (final m in re.allMatches(line)) {
    if (m.start > pos) out.add(TextSpan(text: line.substring(pos, m.start), style: base));
    if (m.group(1) != null) {
      out.add(TextSpan(
          text: m.group(1),
          style: (base ?? const TextStyle()).copyWith(fontWeight: FontWeight.w700)));
    } else if (m.group(2) != null) {
      out.add(TextSpan(
          text: m.group(2),
          style: (base ?? const TextStyle()).copyWith(
              fontFamily: 'monospace',
              backgroundColor: theme.colorScheme.surfaceContainerHighest)));
    } else {
      out.add(TextSpan(
          text: m.group(3),
          style: (base ?? const TextStyle()).copyWith(fontStyle: FontStyle.italic)));
    }
    pos = m.end;
  }
  if (pos < line.length) out.add(TextSpan(text: line.substring(pos), style: base));
  return out;
}

/// Ganze Ansicht „Archiv fragen“ (ersetzt Liste + Detail).
class ArchiveChatPage extends ConsumerWidget {
  const ArchiveChatPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final enabled = ref.watch(aiEnabledProvider);
    return ColoredBox(
      color: surfaces.list,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: kTitlebarInset),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
          child: Row(children: [
            Icon(Icons.auto_awesome, size: 20, color: Theme.of(context).colorScheme.accentText),
            const SizedBox(width: 10),
            Text(s.askArchive, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                border: Border.all(color: surfaces.hairline),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text('Paperless AI', style: TextStyle(fontSize: 10.5, color: surfaces.muted)),
            ),
          ]),
        ),
        Divider(height: 1, color: surfaces.hairline),
        Expanded(
          child: enabled
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: const ChatPanel(),
                  ),
                )
              : const AiDisabledHint(),
        ),
      ]),
    );
  }
}

class AiDisabledHint extends StatelessWidget {
  final bool compact;
  const AiDisabledHint({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return EmptyState(
      icon: Icons.auto_awesome_outlined,
      title: s.aiOffTitle,
      message: compact ? s.aiOffShort : s.aiOffMessage,
    );
  }
}
