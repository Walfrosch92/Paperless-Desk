import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/drag_out.dart';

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

  /// Spalten aus der gespeicherten Ansicht (null = nach Breite automatisch).
  final List<String>? fields;
  const DocumentTable({
    super.key,
    required this.docs,
    required this.loadingMore,
    required this.scroll,
    required this.onTap,
    this.fields,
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
      final auto = <_Col>[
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
      final cols = fields == null
          ? auto
          : [for (final f in fields!) ?_columnFor(context, s, meta, f)];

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
                    child: DocDragOut(
                      doc: d,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => onTap(d.id),
                        child: Row(children: [for (final col in cols) cellFor(col, d, fg)]),
                      ),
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


/// Standardfelder der Tabelle (wie die Weboberfläche).
const kDefaultTableFields = ['asn', 'title', 'correspondent', 'documenttype', 'tag', 'created'];

/// Alle wählbaren Felder einer Ansicht.
List<String> tableFieldKeys(Metadata meta) => [
      'title',
      'created',
      'added',
      'asn',
      'correspondent',
      'documenttype',
      'storagepath',
      'tag',
      'pagecount',
      'note',
      for (final f in meta.customFields.values) 'custom_field_${f.id}',
    ];

String tableFieldLabel(S s, Metadata meta, String f) => switch (f) {
      'title' => s.title,
      'created' => s.sortCreated,
      'added' => s.sortAdded,
      'asn' => s.asn,
      'correspondent' => s.correspondent,
      'documenttype' => s.documentType,
      'storagepath' => s.storagePath,
      'tag' => s.tags,
      'pagecount' => s.pages,
      'note' => s.notes,
      _ when f.startsWith('custom_field_') =>
        meta.customFields[int.tryParse(f.substring(13))]?.name ?? f,
      _ => f,
    };

_Col? _columnFor(BuildContext context, S s, Metadata meta, String f) {
  final label = tableFieldLabel(s, meta, f);
  return switch (f) {
    'title' => _Col(label, null, SortField.title, (d) => d.title),
    'created' => _Col(label, 96, SortField.created, (d) => formatDate(context, d.created)),
    'added' => _Col(label, 96, SortField.added, (d) => formatDate(context, d.added)),
    'asn' => _Col(label, 70, SortField.asn, (d) => d.asn?.toString() ?? ''),
    'correspondent' => _Col(label, 150, SortField.correspondent,
        (d) => meta.correspondents[d.correspondent]?.name ?? ''),
    'documenttype' => _Col(label, 140, null, (d) => meta.documentTypes[d.documentType]?.name ?? ''),
    'storagepath' => _Col(label, 140, null, (d) => meta.storagePaths[d.storagePath]?.name ?? ''),
    'tag' => _Col(label, 170, null, (_) => '', tags: true),
    'pagecount' => _Col(label, 60, null, (d) => d.pageCount?.toString() ?? ''),
    'note' => _Col(label, 60, null, (d) => d.notesCount > 0 ? '${d.notesCount}' : ''),
    _ when f.startsWith('custom_field_') => _Col(label, 130, null, (d) {
        final id = int.tryParse(f.substring(13));
        final v = d.customFields.where((c) => c.field == id).firstOrNull?.value;
        if (v == null) return '';
        final field = meta.customFields[id];
        if (field?.dataType == 'select') {
          return field!.options.where((o) => '${o.id}' == '$v').firstOrNull?.label ?? '$v';
        }
        if (v is bool) return v ? '✓' : '';
        return '$v';
      }),
    _ => null,
  };
}
