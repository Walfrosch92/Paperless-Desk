import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/pickers.dart';
import '../../shared/widgets.dart';

/// Papierkorb: gelöschte Dokumente wiederherstellen oder endgültig löschen.
class TrashPage extends ConsumerStatefulWidget {
  const TrashPage({super.key});

  @override
  ConsumerState<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends ConsumerState<TrashPage> {
  final _sel = <int>{};
  bool _busy = false;

  Future<void> _run(Future<void> Function() f, {String? done}) async {
    setState(() => _busy = true);
    try {
      await f();
      _sel.clear();
      ref.invalidate(trashProvider);
      ref.invalidate(documentListProvider);
      ref.invalidate(inboxCountProvider);
      ref.invalidate(metadataProvider);
      if (done != null && mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, errorText(context.s, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(List<int> ids) =>
      _run(() => ref.read(clientProvider).restoreFromTrash(ids), done: context.s.restored(ids.length));

  Future<void> _deleteForever(List<int> ids) async {
    final s = context.s;
    final ok = await confirm(context,
        title: s.deleteForeverTitle(ids.length),
        message: s.deleteForeverMessage,
        action: s.deleteForever,
        destructive: true);
    if (ok) await _run(() => ref.read(clientProvider).emptyTrash(ids));
  }

  Future<void> _emptyAll() async {
    final s = context.s;
    final ok = await confirm(context,
        title: s.emptyTrash, message: s.emptyTrashMessage, action: s.emptyTrash, destructive: true);
    if (ok) await _run(() => ref.read(clientProvider).emptyTrash());
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final trash = ref.watch(trashProvider);
    final docs = trash.value ?? const <Document>[];
    _sel.retainAll(docs.map((d) => d.id));
    final sel = _sel.toList();

    return ColoredBox(
      color: surfaces.list,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: kTitlebarInset),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 16, 4),
          child: Row(children: [
            Icon(Icons.delete_outline, size: 20, color: scheme.accentText),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.trash, style: t.titleMedium),
                Text(s.nDocuments(docs.length), style: t.bodySmall),
              ]),
            ),
            if (sel.isNotEmpty) ...[
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _restore(sel),
                icon: const Icon(Icons.restore, size: 18),
                label: Text('${s.restore} (${sel.length})'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _deleteForever(sel),
                style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
                icon: const Icon(Icons.delete_forever_outlined, size: 18),
                label: Text(s.deleteForever),
              ),
              const SizedBox(width: 8),
            ],
            FilledButton.tonalIcon(
              onPressed: _busy || docs.isEmpty ? null : _emptyAll,
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: Text(s.emptyTrash),
            ),
            const SizedBox(width: 4),
            ToolButton(
              icon: Icons.refresh,
              tooltip: s.reload,
              onPressed: () => ref.invalidate(trashProvider),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          child: Text(s.trashSub, style: TextStyle(fontSize: 12, color: surfaces.muted)),
        ),
        Divider(height: 1, color: surfaces.hairline),
        Expanded(
          child: trash.when(
            loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            error: (e, _) => EmptyState(
              icon: Icons.cloud_off_outlined,
              title: s.loadFailed,
              message: errorText(s, e),
              action: OutlinedButton(
                  onPressed: () => ref.invalidate(trashProvider), child: Text(s.retry)),
            ),
            data: (_) => docs.isEmpty
                ? EmptyState(icon: Icons.delete_outline, title: s.trashEmpty)
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: docs.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, indent: 24, endIndent: 24, color: surfaces.hairline),
                    itemBuilder: (_, i) => _row(context, docs[i]),
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, Document d) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final meta = ref.watch(metaProvider);
    final selected = _sel.contains(d.id);
    final corr = namedLabel(meta, NamedKind.correspondent, d.correspondent);
    return InkWell(
      onTap: () => setState(() => selected ? _sel.remove(d.id) : _sel.add(d.id)),
      child: Container(
        color: selected ? surfaces.selection : null,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Row(children: [
          Checkbox(
            value: selected,
            onChanged: (v) => setState(() => v == true ? _sel.add(d.id) : _sel.remove(d.id)),
          ),
          const SizedBox(width: 6),
          // Vorschaubilder gelöschter Dokumente liefert Paperless nicht.
          Container(
            width: 34,
            height: 44,
            decoration: BoxDecoration(
              color: surfaces.canvas,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: surfaces.hairline),
            ),
            child: Icon(Icons.description_outlined, size: 18, color: surfaces.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.title.isEmpty ? '#${d.id}' : d.title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: selected ? surfaces.selectionText : null)),
              Text(
                [?corr, formatDate(context, d.created)].join(' · '),
                style: TextStyle(fontSize: 12, color: surfaces.muted),
              ),
            ]),
          ),
          if (d.deletedAt != null)
            Text(s.deletedOn(formatDate(context, d.deletedAt)),
                style: TextStyle(fontSize: 12, color: surfaces.muted)),
          const SizedBox(width: 12),
          ToolButton(
            icon: Icons.restore,
            tooltip: s.restore,
            onPressed: _busy ? null : () => _restore([d.id]),
          ),
          ToolButton(
            icon: Icons.delete_forever_outlined,
            tooltip: s.deleteForever,
            onPressed: _busy ? null : () => _deleteForever([d.id]),
          ),
        ]),
      ),
    );
  }
}
