import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/document_query.dart';
import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';

/// Tabellenansicht der Dokumentliste – wie „Tabelle“ in der Weboberfläche.
/// Spalten werden je nach verfügbarer Breite ein- und ausgeblendet;
/// ein Klick auf den Spaltenkopf sortiert.
class DocumentTable extends ConsumerWidget {
  final List<Document> docs;
  final bool loadingMore;
  final ScrollController scroll;
  final ValueChanged<int> onTap;
  const DocumentTable({
    super.key,
    required this.docs,
    required this.loadingMore,
    required this.scroll,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final sel = ref.watch(selectionProvider);
    final meta = ref.watch(metaProvider);
    final query = ref.watch(queryProvider);
    final surfaces = Surfaces.of(context);

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final cols = <_Col>[
        if (w > 520) _Col(s.asn, 70, SortField.asn, (d) => d.asn?.toString() ?? ''),
        _Col(s.title, null, SortField.title, (d) => d.title),
        if (w > 380)
          _Col(s.correspondent, 150, SortField.correspondent,
              (d) => meta.correspondents[d.correspondent]?.name ?? ''),
        if (w > 640)
          _Col(s.documentType, 140, null, (d) => meta.documentTypes[d.documentType]?.name ?? ''),
        if (w > 760) _Col(s.tags, 170, null, (_) => '', tags: true),
        if (w > 300) _Col(s.sortCreated, 96, SortField.created, (d) => formatDate(context, d.created)),
      ];

      Widget cellFor(_Col col, Document d, Color? fg) {
        final Widget child = col.tags
            ? ClipRect(
                child: Wrap(spacing: 4, runSpacing: 2, children: [
                  for (final t in d.tags.map((id) => meta.tags[id]).whereType<Tag>().take(3))
                    TagChip(t, small: true),
                ]),
              )
            : Text(
                col.value(d),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: fg,
                  fontWeight: col.sort == SortField.title ? FontWeight.w600 : null,
                ),
              );
        final pad = Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: child);
        return col.width == null ? Expanded(child: pad) : SizedBox(width: col.width, child: pad);
      }

      Widget header(_Col col) {
        final active = col.sort != null && query.sort == col.sort && query.search.trim().isEmpty;
        final label = Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(col.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: surfaces.muted)),
          ),
          if (active)
            Icon(query.descending ? Icons.arrow_downward : Icons.arrow_upward, size: 12, color: surfaces.muted),
        ]);
        final child = InkWell(
          onTap: col.sort == null
              ? null
              : () => ref
                  .read(sortProvider.notifier)
                  .set(col.sort!, active ? !query.descending : col.sort != SortField.title),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: label,
          ),
        );
        return col.width == null ? Expanded(child: child) : SizedBox(width: col.width, child: child);
      }

      return Column(children: [
        Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: surfaces.hairline))),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [for (final col in cols) header(col)]),
        ),
        Expanded(
          child: Scrollbar(
            controller: scroll,
            child: ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: docs.length + (loadingMore ? 1 : 0),
              itemExtent: 34,
              itemBuilder: (_, i) {
                if (i == docs.length) {
                  return const Center(
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  );
                }
                final d = docs[i];
                final selected = sel.ids.contains(d.id);
                final fg = selected ? surfaces.selectionText : null;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  child: Material(
                    color: selected
                        ? surfaces.selection
                        : (i.isOdd ? surfaces.canvas.withValues(alpha: 0.45) : Colors.transparent),
                    borderRadius: BorderRadius.circular(6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => onTap(d.id),
                      child: Row(children: [for (final col in cols) cellFor(col, d, fg)]),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ]);
    });
  }
}

class _Col {
  final String label;
  final double? width;
  final SortField? sort;
  final String Function(Document) value;
  final bool tags;
  const _Col(this.label, this.width, this.sort, this.value, {this.tags = false});
}
