import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/document_query.dart';
import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/server.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/server_logo.dart';
import '../../shared/pickers.dart';
import '../../shared/widgets.dart';

/// Übersicht: Kennzahlen, Dateitypen, zuletzt hinzugefügte Dokumente und
/// die gespeicherten Ansichten, die „auf der Übersicht“ stehen.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  void _reload(WidgetRef ref) {
    ref.invalidate(statisticsProvider);
    ref.invalidate(recentDocumentsProvider);
    ref.invalidate(viewPreviewProvider);
    ref.invalidate(metadataProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final stats = ref.watch(statisticsProvider);
    final views = sortViews(
      ref.watch(metaProvider).savedViews.where((v) => v.showOnDashboard).toList(),
      ref.watch(viewOrderProvider('dashboard')).value,
    );

    return ColoredBox(
      color: surfaces.list,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: kTitlebarInset),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
            child: Row(
              children: [
                Icon(
                  Icons.space_dashboard_outlined,
                  size: 20,
                  color: scheme.accentText,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(s.dashboard, style: t.titleMedium)),
                if (views.length > 1)
                  ToolButton(
                    icon: Icons.swap_vert,
                    tooltip: s.reorderViews,
                    onPressed: () => showReorderViews(context, ref, 'dashboard', views),
                  ),
                ToolButton(
                  icon: Icons.refresh,
                  tooltip: s.reload,
                  onPressed: () => _reload(ref),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: surfaces.hairline),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              children: [
                if (ref.watch(serverLogoProvider).value != null) ...[
                  _Welcome(title: ref.watch(clientProvider).appTitle),
                  const SizedBox(height: 20),
                ],
                stats.when(
                  loading: () => const SizedBox(
                    height: 96,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  error: (e, _) => _Card(
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_outlined,
                          size: 18,
                          color: scheme.error,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('${s.loadFailed}: ${errorText(s, e)}'),
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(statisticsProvider),
                          child: Text(s.retry),
                        ),
                      ],
                    ),
                  ),
                  data: (st) => _StatsBlock(st),
                ),
                const SizedBox(height: 24),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = (c.maxWidth / 420).floor().clamp(1, 3);
                    final w = (c.maxWidth - (cols - 1) * 16) / cols;
                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        SizedBox(
                          width: w,
                          child: _DocListCard(
                            icon: Icons.schedule,
                            title: s.recentlyAdded,
                            docs: ref.watch(recentDocumentsProvider),
                            onShowAll: () {
                              ref
                                  .read(sidebarProvider.notifier)
                                  .select(const AllItem());
                              ref
                                  .read(sortProvider.notifier)
                                  .set(SortField.added, true);
                            },
                          ),
                        ),
                        for (final v in views)
                          SizedBox(
                            width: w,
                            child: _DocListCard(
                              icon: Icons.bookmark_outline,
                              title: v.name,
                              docs: ref.watch(viewPreviewProvider(v)),
                              onShowAll: () => ref
                                  .read(sidebarProvider.notifier)
                                  .select(FilterItem(FilterKind.view, v.id)),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (views.isEmpty) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(Icons.info_outline, size: 15, color: surfaces.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.dashboardViewsHint,
                          style: TextStyle(fontSize: 12, color: surfaces.muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    return Material(
      color: surfaces.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: BorderSide(color: surfaces.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

class _StatsBlock extends ConsumerWidget {
  final Statistics st;
  const _StatsBlock(this.st);

  static String _n(BuildContext context, int v) {
    // Tausenderpunkte ohne zusätzliches Paket
    final s = v.toString();
    final sep = Localizations.localeOf(context).languageCode == 'de'
        ? '.'
        : ',';
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(sep);
      b.write(s[i]);
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    final sidebar = ref.read(sidebarProvider.notifier);

    var tileWidth = 190.0;
    Widget tile(
      IconData icon,
      String label,
      String value, {
      VoidCallback? onTap,
      bool accent = false,
    }) => SizedBox(
      width: tileWidth,
      child: _Card(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: accent
                          ? scheme.accentText
                          : Surfaces.of(context).muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Surfaces.of(context).muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    color: accent ? scheme.accentText : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, c) {
          // Kacheln gleichmäßig auf die Zeilen verteilen (keine halbleere letzte Zeile).
          final n = st.currentAsn != null ? 8 : 7;
          final fit = ((c.maxWidth + 12) / (170 + 12)).floor().clamp(1, n);
          final rows = (n / fit).ceil();
          final cols = (n / rows).ceil();
          tileWidth = ((c.maxWidth - (cols - 1) * 12) / cols).floorToDouble();
          return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            tile(
              Icons.folder_copy_outlined,
              s.statDocuments,
              _n(context, st.documentsTotal),
              onTap: () => sidebar.select(const AllItem()),
            ),
            tile(
              Icons.inbox_outlined,
              s.statInbox,
              _n(context, st.documentsInbox),
              accent: st.documentsInbox > 0,
              onTap: () => sidebar.select(const InboxItem()),
            ),
            tile(
              Icons.label_outline,
              s.statTags,
              _n(context, st.tagCount),
              onTap: () => sidebar.select(const ManageItem()),
            ),
            tile(
              Icons.person_outline,
              s.statCorrespondents,
              _n(context, st.correspondentCount),
              onTap: () => sidebar.select(const ManageItem()),
            ),
            tile(
              Icons.description_outlined,
              s.statTypes,
              _n(context, st.documentTypeCount),
              onTap: () => sidebar.select(const ManageItem()),
            ),
            tile(
              Icons.folder_outlined,
              s.statPaths,
              _n(context, st.storagePathCount),
              onTap: () => sidebar.select(const ManageItem()),
            ),
            tile(
              Icons.text_fields,
              s.statCharacters,
              _n(context, st.characterCount),
            ),
            if (st.currentAsn != null)
              tile(
                Icons.numbers,
                s.statNextAsn,
                _n(context, st.currentAsn! + 1),
              ),
          ],
        );
        }),
        if (st.fileTypes.isNotEmpty) ...[
          const SizedBox(height: 16),
          _FileTypes(st.fileTypes),
        ],
      ],
    );
  }
}

class _FileTypes extends StatelessWidget {
  final List<({String mimeType, int count})> types;
  const _FileTypes(this.types);

  static String _label(String mime) => switch (mime) {
    'application/pdf' => 'PDF',
    'image/jpeg' => 'JPEG',
    'image/png' => 'PNG',
    'image/tiff' => 'TIFF',
    'image/webp' => 'WebP',
    'text/plain' => 'Text',
    'message/rfc822' => 'E-Mail',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document' =>
      'Word',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' =>
      'Excel',
    'application/vnd.oasis.opendocument.text' => 'ODT',
    _ => mime.contains('/') ? mime.split('/').last.toUpperCase() : mime,
  };

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final sorted = [...types]..sort((a, b) => b.count.compareTo(a.count));
    // höchstens 5 Segmente, Rest zusammenfassen
    final shown = sorted.take(5).toList();
    final rest = sorted.skip(5).fold<int>(0, (a, e) => a + e.count);
    final total = sorted.fold<int>(0, (a, e) => a + e.count);
    final palette = [
      scheme.accentText,
      const Color(0xFF5B8DEF),
      const Color(0xFFE5B53A),
      const Color(0xFFC86AA8),
      const Color(0xFF8E7CC3),
      surfaces.muted,
    ];
    final segments = [
      for (var i = 0; i < shown.length; i++)
        (_label(shown[i].mimeType), shown[i].count, palette[i]),
      if (rest > 0) (s.otherTypes, rest, palette.last),
    ];

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.fileTypes,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final (l, c, col) in segments)
                    Expanded(
                      flex: (c * 1000 / (total == 0 ? 1 : total)).round().clamp(
                        1,
                        1000,
                      ),
                      child: Tooltip(
                        message: '$l: $c',
                        child: Container(color: col),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              for (final (l, c, col) in segments)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: col,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(l, style: const TextStyle(fontSize: 12)),
                    const SizedBox(width: 4),
                    Text(
                      '$c · ${(c * 100 / (total == 0 ? 1 : total)).toStringAsFixed(0)} %',
                      style: TextStyle(fontSize: 12, color: surfaces.muted),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocListCard extends ConsumerWidget {
  final IconData icon;
  final String title;
  final AsyncValue<PageResult<Document>> docs;
  final VoidCallback onShowAll;
  const _DocListCard({
    required this.icon,
    required this.title,
    required this.docs,
    required this.onShowAll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final meta = ref.watch(metaProvider);

    return _Card(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Icon(icon, size: 16, color: scheme.accentText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (docs.value != null)
                  Text(
                    '${docs.value!.count}',
                    style: TextStyle(fontSize: 12, color: surfaces.muted),
                  ),
                TextButton(onPressed: onShowAll, child: Text(s.showAll)),
              ],
            ),
          ),
          Divider(height: 1, color: surfaces.hairline),
          docs.when(
            loading: () => const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                errorText(s, e),
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ),
            data: (r) => r.results.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      s.noDocumentsHere,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: surfaces.muted),
                    ),
                  )
                : Column(
                    children: [
                      for (final d in r.results)
                        InkWell(
                          onTap: () {
                            ref
                                .read(sidebarProvider.notifier)
                                .select(const AllItem());
                            ref.read(selectionProvider.notifier).only(d.id);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 7,
                            ),
                            child: Row(
                              children: [
                                DocThumb(
                                  d.id,
                                  width: 26,
                                  height: 34,
                                  radius: 3,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        d.title.isEmpty ? '#${d.id}' : d.title,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        [
                                          ?namedLabel(
                                            meta,
                                            NamedKind.correspondent,
                                            d.correspondent,
                                          ),
                                          formatDate(context, d.created),
                                        ].join(' · '),
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: surfaces.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                for (final tid in d.tags.take(2))
                                  if (meta.tags[tid] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4),
                                      child: TagChip(
                                        meta.tags[tid]!,
                                        small: true,
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}


/// Kopf der Startseite mit dem eigenen Logo der Weboberfläche.
class _Welcome extends StatelessWidget {
  final String? title;
  const _Welcome({this.title});

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: surfaces.canvas,
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Row(children: [
        const ServerLogo(height: 56, maxWidth: 280),
        if (title != null && title != 'Paperless-ngx') ...[
          const SizedBox(width: 20),
          Expanded(
            child: Text(title!,
                style: Theme.of(context).textTheme.titleLarge, overflow: TextOverflow.ellipsis),
          ),
        ],
      ]),
    );
  }
}


/// Ansichten per Ziehen anordnen; gespeichert in den UI-Einstellungen von
/// Paperless, gilt also auch in der Weboberfläche.
Future<void> showReorderViews(
  BuildContext context,
  WidgetRef ref,
  String where,
  List<SavedView> views,
) async {
  final s = context.s;
  final list = [...views];
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(s.reorderViews),
        content: SizedBox(
          width: 380,
          height: (list.length * 44.0).clamp(88, 420),
          child: ReorderableListView(
            buildDefaultDragHandles: false,
            onReorder: (a, b) => setState(() {
              if (b > a) b--;
              list.insert(b, list.removeAt(a));
            }),
            children: [
              for (final (i, v) in list.indexed)
                ListTile(
                  key: ValueKey(v.id),
                  dense: true,
                  leading: const Icon(Icons.bookmark_border, size: 18),
                  title: Text(v.name),
                  trailing: ReorderableDragStartListener(
                    index: i,
                    child: const MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Icon(Icons.drag_handle, size: 18),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.save)),
        ],
      ),
    ),
  );
  if (ok != true) return;
  try {
    await ref.read(clientProvider).setViewOrder(where, [for (final v in list) v.id]);
    ref.invalidate(viewOrderProvider(where));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(s, e))));
    }
  }
}
