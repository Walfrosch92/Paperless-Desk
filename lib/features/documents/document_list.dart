import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'document_table.dart';
import '../../core/platform/drag_out.dart';
import 'inbox_mode.dart';
import 'unsaved_changes.dart';
import '../../l10n/strings_more.dart';

import '../../core/api/document_query.dart';
import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import '../shell/sidebar.dart';
import 'filter_bar.dart';

/// Fokus des Suchfelds – für ⌘/Strg+F.
final listSearchFocus = FocusNode(debugLabel: 'listSearch');

class DocumentListPane extends ConsumerStatefulWidget {
  const DocumentListPane({super.key});

  @override
  ConsumerState<DocumentListPane> createState() => _DocumentListPaneState();
}

class _DocumentListPaneState extends ConsumerState<DocumentListPane> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) {
        ref.read(documentListProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => ref.read(searchProvider.notifier).set(v),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final t = Theme.of(context).textTheme;
    final item = ref.watch(sidebarProvider);
    final meta = ref.watch(metaProvider);
    final list = ref.watch(documentListProvider);
    final query = ref.watch(queryProvider);
    final layout = ref.watch(layoutProvider);
    // Gespeicherte Ansicht: eigene Darstellung wie in der Weboberfläche.
    final view = item is FilterItem && item.kind == FilterKind.view
        ? meta.savedViews.where((v) => v.id == item.id).firstOrNull
        : null;
    final style = switch (view?.displayMode) {
      'table' => 'table',
      'smallCards' => 'list',
      'largeCards' => 'grid',
      _ => layout.style,
    };
    Future<void> setStyle(String v) async {
      if (view == null) {
        ref.read(layoutProvider.notifier).setStyle(v);
        return;
      }
      final mode = switch (v) {
        'table' => 'table',
        'grid' => 'largeCards',
        _ => 'smallCards',
      };
      await ref.read(metadataProvider.notifier).saveView(view.id, {
        'display_mode': mode,
      });
    }

    // Suchfeld leeren, wenn die Ansicht wechselt.
    ref.listen(searchProvider, (_, v) {
      if (v.isEmpty && _search.text.isNotEmpty) _search.clear();
    });
    // Nach oben scrollen bei neuer Abfrage.
    ref.listen(queryProvider, (_, _) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });

    final tag = sidebarTag(item, meta);
    final total = list.value?.total;

    return Container(
      color: surfaces.list,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: kTitlebarInset),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
            child: Row(
              children: [
                if (tag != null) ...[
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: tag.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sidebarTitle(context, item, meta),
                        style: t.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        total == null ? ' ' : s.nDocuments(total),
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (item is InboxItem && (total ?? 0) > 0)
                  ToolButton(
                    icon: Icons.playlist_play,
                    tooltip: s.inboxMode,
                    onPressed: () => showInboxMode(context),
                  ),
                _SortMenu(query: query),
                MenuAnchor(
                  builder: (context, c, _) => ToolButton(
                    icon: switch (style) {
                      'grid' => Icons.grid_view_outlined,
                      'table' => Icons.table_rows_outlined,
                      _ => Icons.view_list_outlined,
                    },
                    tooltip: s.displayStyle,
                    onPressed: () => c.isOpen ? c.close() : c.open(),
                  ),
                  menuChildren: [
                    for (final (v, icon, label) in [
                      ('list', Icons.view_list_outlined, s.listView),
                      ('grid', Icons.grid_view_outlined, s.gridView),
                      ('table', Icons.table_rows_outlined, s.tableView),
                    ])
                      MenuItemButton(
                        leadingIcon: Icon(icon, size: 16),
                        trailingIcon: style == v
                            ? const Icon(Icons.check, size: 16)
                            : null,
                        onPressed: () => setStyle(v),
                        child: Text(label),
                      ),
                    if (view != null) ...[
                      const Divider(),
                      SubmenuButton(
                        leadingIcon: const Icon(
                          Icons.view_column_outlined,
                          size: 16,
                        ),
                        menuChildren: [
                          for (final f in tableFieldKeys(meta))
                            MenuItemButton(
                              closeOnActivate: false,
                              leadingIcon: Icon(
                                (view.displayFields ?? kDefaultTableFields)
                                        .contains(f)
                                    ? Icons.check_box
                                    : Icons.check_box_outline_blank,
                                size: 16,
                              ),
                              onPressed: () {
                                final cur = [
                                  ...(view.displayFields ??
                                      kDefaultTableFields),
                                ];
                                cur.contains(f) ? cur.remove(f) : cur.add(f);
                                if (!cur.contains('title'))
                                  cur.insert(0, 'title');
                                ref.read(metadataProvider.notifier).saveView(
                                  view.id,
                                  {'display_fields': cur},
                                );
                              },
                              child: Text(tableFieldLabel(s, meta, f)),
                            ),
                        ],
                        child: Text(s.displayFields),
                      ),
                      if (view.displayMode != null ||
                          view.displayFields != null)
                        MenuItemButton(
                          leadingIcon: const Icon(Icons.restart_alt, size: 16),
                          onPressed: () =>
                              ref.read(metadataProvider.notifier).saveView(
                                view.id,
                                {'display_mode': null, 'display_fields': null},
                              ),
                          child: Text(s.resetDisplay),
                        ),
                    ],
                  ],
                ),
                ToolButton(
                  icon: Icons.refresh,
                  tooltip: s.reload,
                  onPressed: () {
                    ref.invalidate(documentListProvider);
                    ref.invalidate(inboxCountProvider);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Focus(
              onKeyEvent: (_, e) {
                if (e is KeyDownEvent &&
                    e.logicalKey == LogicalKeyboardKey.escape) {
                  _search.clear();
                  ref.read(searchProvider.notifier).set('');
                  listSearchFocus.unfocus();
                  return KeyEventResult.handled;
                }
                if (e is KeyDownEvent &&
                    e.logicalKey == LogicalKeyboardKey.arrowDown) {
                  listSearchFocus.unfocus();
                  ref.read(selectionProvider.notifier).move(1);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _search,
                focusNode: listSearchFocus,
                onChanged: _onSearch,
                onSubmitted: (v) {
                  _debounce?.cancel();
                  ref.read(searchProvider.notifier).set(v);
                },
                decoration: InputDecoration(
                  hintText: s.searchFulltext,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () {
                            _search.clear();
                            ref.read(searchProvider.notifier).set('');
                            setState(() {});
                          },
                        ),
                ),
              ),
            ),
          ),
          const FilterBar(),
          Divider(height: 1, color: surfaces.hairline),
          Expanded(
            child: list.when(
              skipLoadingOnReload: false,
              loading: () => const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              ),
              error: (e, _) => EmptyState(
                icon: Icons.cloud_off_outlined,
                title: s.loadFailed,
                message: errorText(s, e),
                action: OutlinedButton(
                  onPressed: () => ref.invalidate(documentListProvider),
                  child: Text(s.retry),
                ),
              ),
              data: (d) {
                if (d.items.isEmpty) {
                  return item is InboxItem && query.search.isEmpty
                      ? EmptyState(
                          icon: Icons.task_alt,
                          title: s.inboxEmpty,
                          message: s.inboxEmptySub,
                        )
                      : EmptyState(
                          icon: Icons.search_off,
                          title: s.noDocuments,
                          message: query.search.isNotEmpty
                              ? s.noDocumentsSearch
                              : null,
                        );
                }
                return switch (style) {
                  'grid' => _Grid(
                    docs: d.items,
                    loadingMore: d.loadingMore,
                    scroll: _scroll,
                  ),
                  'table' => DocumentTable(
                    docs: d.items,
                    loadingMore: d.loadingMore,
                    scroll: _scroll,
                    onTap: (id) => _onDocTap(context, ref, id),
                    fields: view?.displayFields,
                  ),
                  _ => _List(
                    docs: d.items,
                    loadingMore: d.loadingMore,
                    scroll: _scroll,
                  ),
                };
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SortMenu extends ConsumerWidget {
  final DocumentQuery query;
  const _SortMenu({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final labels = {
      SortField.created: s.sortCreated,
      SortField.added: s.sortAdded,
      SortField.modified: s.sortModified,
      SortField.title: s.sortTitle,
      SortField.correspondent: s.correspondent,
      SortField.asn: s.asn,
    };
    final searching = query.search.trim().isNotEmpty;
    return MenuAnchor(
      builder: (context, c, _) => ToolButton(
        icon: Icons.sort,
        tooltip: searching
            ? s.sortedByRelevance
            : '${s.sort}: ${labels[query.sort]}',
        onPressed: searching ? null : () => c.isOpen ? c.close() : c.open(),
      ),
      menuChildren: [
        for (final f in SortField.values)
          MenuItemButton(
            leadingIcon: Icon(query.sort == f ? Icons.check : null, size: 16),
            onPressed: () =>
                ref.read(sortProvider.notifier).set(f, query.descending),
            child: Text(labels[f]!),
          ),
        const Divider(),
        MenuItemButton(
          leadingIcon: Icon(query.descending ? Icons.check : null, size: 16),
          onPressed: () =>
              ref.read(sortProvider.notifier).set(query.sort, true),
          child: Text(s.descending),
        ),
        MenuItemButton(
          leadingIcon: Icon(!query.descending ? Icons.check : null, size: 16),
          onPressed: () =>
              ref.read(sortProvider.notifier).set(query.sort, false),
          child: Text(s.ascending),
        ),
      ],
    );
  }
}

Future<void> _onDocTap(BuildContext context, WidgetRef ref, int id) async {
  shellFocus.requestFocus();
  final k = HardwareKeyboard.instance;
  final toggle = isPrimaryModifierPressed(), range = k.isShiftPressed;
  // Ungespeicherte Änderungen? Erst fragen (Speichern/Verwerfen).
  if (!await confirmLeaveDocument(context)) return;
  ref.read(selectionProvider.notifier).click(id, toggle: toggle, range: range);
}

class _List extends ConsumerWidget {
  final List<Document> docs;
  final bool loadingMore;
  final ScrollController scroll;
  const _List({
    required this.docs,
    required this.loadingMore,
    required this.scroll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(selectionProvider);
    return Scrollbar(
      controller: scroll,
      child: ListView.builder(
        controller: scroll,
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: docs.length + (loadingMore ? 1 : 0),
        itemExtent: 84,
        itemBuilder: (_, i) {
          if (i == docs.length) {
            return const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          final d = docs[i];
          return DocDragOut(
            doc: d,
            child: DocumentRow(
              doc: d,
              selected: sel.ids.contains(d.id),
              onTap: () => _onDocTap(context, ref, d.id),
            ),
          );
        },
      ),
    );
  }
}

class DocumentRow extends ConsumerWidget {
  final Document doc;
  final bool selected;
  final VoidCallback onTap;

  const DocumentRow({
    super.key,
    required this.doc,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = ref.watch(metaProvider);
    final surfaces = Surfaces.of(context);
    final t = Theme.of(context).textTheme;
    final fg = selected ? surfaces.selectionText : null;
    final corr = doc.correspondent != null
        ? meta.correspondents[doc.correspondent]?.name
        : null;
    final tags = doc.tags.map((id) => meta.tags[id]).whereType<Tag>().toList();
    final sub = [?corr, formatDate(context, doc.created)].join(' · ');
    final hit = doc.highlights == null ? null : _stripHtml(doc.highlights!);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: selected ? surfaces.selection : Colors.transparent,
        borderRadius: BorderRadius.circular(kRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DocThumb(doc.id, width: 48, height: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              doc.title.isEmpty ? '#${doc.id}' : doc.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleSmall?.copyWith(color: fg),
                            ),
                          ),
                          if (doc.notesCount > 0) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.sticky_note_2_outlined,
                              size: 13,
                              color: fg ?? surfaces.muted,
                            ),
                          ],
                          if (doc.asn != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '#${doc.asn}',
                              style: TextStyle(
                                fontSize: 11,
                                color: fg ?? surfaces.muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(
                          color: fg?.withValues(alpha: 0.8),
                        ),
                      ),
                      const Spacer(),
                      if (hit != null && hit.isNotEmpty)
                        Text(
                          hit,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(
                            fontStyle: FontStyle.italic,
                            color: fg?.withValues(alpha: 0.8),
                          ),
                        )
                      else if (tags.isNotEmpty)
                        _TagLine(tags: tags),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _stripHtml(String s) => s
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

class _TagLine extends StatelessWidget {
  final List<Tag> tags;
  const _TagLine({required this.tags});

  @override
  Widget build(BuildContext context) {
    const max = 3;
    return SizedBox(
      height: 18,
      child: Row(
        children: [
          for (final t in tags.take(max)) ...[
            Flexible(child: TagChip(t, small: true)),
            const SizedBox(width: 4),
          ],
          if (tags.length > max)
            Text(
              '+${tags.length - max}',
              style: TextStyle(fontSize: 11, color: Surfaces.of(context).muted),
            ),
        ],
      ),
    );
  }
}

class _Grid extends ConsumerWidget {
  final List<Document> docs;
  final bool loadingMore;
  final ScrollController scroll;
  const _Grid({
    required this.docs,
    required this.loadingMore,
    required this.scroll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(selectionProvider);
    final meta = ref.watch(metaProvider);
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scrollbar(
      controller: scroll,
      child: GridView.builder(
        controller: scroll,
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 170,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.62,
        ),
        itemCount: docs.length,
        itemBuilder: (_, i) {
          final d = docs[i];
          final on = sel.ids.contains(d.id);
          final corr = d.correspondent != null
              ? meta.correspondents[d.correspondent]?.name
              : null;
          return DocDragOut(
            doc: d,
            child: InkWell(
              borderRadius: BorderRadius.circular(kRadius),
              onTap: () => _onDocTap(context, ref, d.id),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: on ? surfaces.selection : null,
                  borderRadius: BorderRadius.circular(kRadius),
                  border: Border.all(
                    color: on ? scheme.accentText : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, c) => DocThumb(
                          d.id,
                          width: c.maxWidth,
                          height: c.maxHeight,
                          radius: 6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      d.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    Text(
                      corr ?? formatDate(context, d.created),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: surfaces.muted),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
