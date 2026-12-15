import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/document_query.dart';
import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/widgets.dart';
import 'detail_pane.dart';
import 'document_actions.dart';
import 'metadata_editor.dart';
import 'unsaved_changes.dart';

/// Posteingang Dokument für Dokument abarbeiten – ganz per Tastatur:
/// ⌘/Strg+↵ = speichern, aus dem Posteingang nehmen und weiter,
/// ⌘/Strg+→ / ← = überspringen / zurück, ⌘/Strg+⇧+V = Vorschläge übernehmen.
Future<void> showInboxMode(BuildContext context) => Navigator.of(context).push(
      PageRouteBuilder(
        opaque: true,
        pageBuilder: (_, _, _) => const _InboxMode(),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );

class _InboxMode extends ConsumerStatefulWidget {
  const _InboxMode();
  @override
  ConsumerState<_InboxMode> createState() => _InboxModeState();
}

class _InboxModeState extends ConsumerState<_InboxMode> {
  List<Document>? _docs;
  int _i = 0;
  int _done = 0;
  bool _busy = false;
  String? _error;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final q = DocumentQuery(
        baseParams: savedViewParams(const [FilterRule(Rule.inInbox, 'true')]),
        sort: SortField.added,
        descending: false,
      );
      final page = await ref.read(clientProvider).documents(q, pageSize: 100);
      if (mounted) setState(() => _docs = page.results);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    }
  }

  Document? get _doc {
    final d = _docs;
    if (d == null || d.isEmpty) return null;
    return d[_i.clamp(0, d.length - 1)];
  }

  Future<void> _go(int delta) async {
    final d = _docs;
    if (d == null || d.isEmpty) return;
    final next = (_i + delta).clamp(0, d.length - 1);
    if (next == _i) return;
    if (!await confirmLeaveDocument(context)) return;
    setState(() => _i = next);
  }

  /// Änderungen speichern, aus dem Posteingang nehmen, weiter.
  Future<void> _finish() async {
    final doc = _doc;
    if (doc == null || _busy) return;
    setState(() => _busy = true);
    try {
      for (final e in UnsavedChanges.instance.dirty) {
        if (!await e.save()) return;
      }
      if (!mounted) return;
      await DocumentActions(context, ref).markDone([doc.id]);
      if (!mounted) return;
      ref.invalidate(documentListProvider);
      ref.invalidate(inboxCountProvider);
      setState(() {
        _docs = [..._docs!]..removeWhere((x) => x.id == doc.id);
        _done++;
        if (_i >= _docs!.length) _i = _docs!.isEmpty ? 0 : _docs!.length - 1;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    if (!await confirmLeaveDocument(context)) return;
    if (mounted) Navigator.pop(context);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final primary = isPrimaryModifierPressed();
    final shift = HardwareKeyboard.instance.isShiftPressed;
    if (k == LogicalKeyboardKey.escape) {
      _close();
      return KeyEventResult.handled;
    }
    if (!primary) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      _finish();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _go(1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _go(-1);
    } else if (shift && k == LogicalKeyboardKey.keyV) {
      applySuggestionsIntent.value++;
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final t = Theme.of(context).textTheme;
    final surfaces = Surfaces.of(context);
    final docs = _docs;
    final doc = _doc;
    final mod = isMac ? '⌘' : 'Strg+';

    Widget body;
    if (_error != null) {
      body = EmptyState(icon: Icons.error_outline, title: _error!);
    } else if (docs == null) {
      body = const Center(child: CircularProgressIndicator(strokeWidth: 2));
    } else if (doc == null) {
      body = EmptyState(
        icon: Icons.task_alt,
        title: s.inboxModeEmpty,
        message: _done > 0 ? s.inboxModeDoneN(_done) : null,
      );
    } else {
      // Aktuelle Fassung (nach dem Speichern) bevorzugen.
      final live = ref.watch(documentProvider(doc.id)).value ?? doc;
      body = Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: ColoredBox(color: surfaces.canvas, child: DocumentPreview(doc: live)),
        ),
        VerticalDivider(width: 1, color: surfaces.hairline),
        SizedBox(
          width: 400,
          child: ColoredBox(
            color: surfaces.list,
            child: MetadataEditor(key: ValueKey(live.id), doc: live),
          ),
        ),
      ]);
    }

    final n = docs?.length ?? 0;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: kTitlebarInset),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            child: Row(children: [
              Icon(Icons.inbox_outlined, color: Theme.of(context).colorScheme.accentText),
              const SizedBox(width: 10),
              Text(s.inboxMode, style: t.titleMedium),
              const SizedBox(width: 12),
              if (n > 0)
                Text(s.nOfM(_i + 1, n), style: TextStyle(color: surfaces.muted)),
              const SizedBox(width: 12),
              Expanded(
                child: doc == null
                    ? const SizedBox()
                    : Text(doc.title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: s.close,
                onPressed: _close,
                icon: const Icon(Icons.close),
              ),
            ]),
          ),
          Divider(height: 1, color: surfaces.hairline),
          Expanded(child: body),
          Divider(height: 1, color: surfaces.hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              TextButton.icon(
                onPressed: doc == null || _i == 0 ? null : () => _go(-1),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: Text('${s.back}  $mod←'),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                onPressed: doc == null || _i >= n - 1 ? null : () => _go(1),
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: Text('${s.skip}  $mod→'),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: doc == null ? null : () => applySuggestionsIntent.value++,
                icon: const Icon(Icons.auto_fix_high_outlined, size: 18),
                label: Text('${s.applySuggestions}  $mod⇧V'),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: doc == null || _busy ? null : _finish,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check, size: 18),
                label: Text('${s.doneAndNext}  $mod↵'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
