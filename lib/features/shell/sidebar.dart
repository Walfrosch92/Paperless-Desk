import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/state/chat.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/widgets.dart';
import '../documents/filter_bar.dart';
import '../admin/admin_strings.dart';
import '../manage/manage_page.dart';
import '../../core/state/server.dart';
import '../settings/settings_dialog.dart';
import '../upload/upload_actions.dart';
import '../upload/upload_status.dart';
import 'server_switcher.dart';
import 'update_banner.dart';
import '../../shared/server_logo.dart';
import '../setup/app_mark.dart';
import '../dashboard/dashboard_page.dart' show showReorderViews;

class Sidebar extends ConsumerStatefulWidget {
  const Sidebar({super.key});

  @override
  ConsumerState<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends ConsumerState<Sidebar> {
  // Aufgeklappte Abschnitte.
  final _open = <FilterKind>{FilterKind.view, FilterKind.tag};

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final meta = ref.watch(metaProvider);
    final metaState = ref.watch(metadataProvider);
    final current = ref.watch(sidebarProvider);
    final inbox = ref.watch(inboxCountProvider).value;
    final client = ref.watch(clientProvider);
    if (ref.watch(slimSidebarProvider))
      return _SlimSidebar(current: current, inbox: inbox);

    final views = meta.savedViews.where((v) => v.showInSidebar).toList();
    final viewList = sortViews(
      views.isNotEmpty ? views : meta.savedViews,
      ref.watch(viewOrderProvider('sidebar')).value,
    );

    Widget section(FilterKind kind, String title, List<Widget> children) {
      if (children.isEmpty) return const SizedBox.shrink();
      final open = _open.contains(kind);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () =>
                setState(() => open ? _open.remove(kind) : _open.add(kind)),
            child: SectionLabel(
              title,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (kind == FilterKind.view && open && viewList.length > 1)
                    Tooltip(
                      message: s.reorderViews,
                      child: InkWell(
                        onTap: () =>
                            showReorderViews(context, ref, 'sidebar', viewList),
                        child: Icon(
                          Icons.swap_vert,
                          size: 15,
                          color: surfaces.muted,
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    open ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: surfaces.muted,
                  ),
                ],
              ),
            ),
          ),
          if (open) ...children,
        ],
      );
    }

    return Container(
      width: kSidebarWidth,
      color: surfaces.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: kTitlebarInset),
          const _SidebarHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: () => pickAndUpload(context, ref),
                    icon: const Icon(Icons.upload_file_outlined, size: 18),
                    label: Text(s.upload),
                  ),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: s.scan,
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 40),
                      maximumSize: const Size(44, 40),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => scanAndUpload(context, ref),
                    child: const Icon(
                      Icons.document_scanner_outlined,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                SectionLabel(s.library),
                _Entry(
                  icon: Icons.space_dashboard_outlined,
                  label: s.dashboard,
                  selected: current == const DashboardItem(),
                  onTap: () => ref
                      .read(sidebarProvider.notifier)
                      .select(const DashboardItem()),
                ),
                _Entry(
                  icon: Icons.inbox_outlined,
                  label: s.inbox,
                  badge: (inbox ?? 0) > 0 ? '$inbox' : null,
                  selected: current == const InboxItem(),
                  onTap: () => ref
                      .read(sidebarProvider.notifier)
                      .select(const InboxItem()),
                ),
                _Entry(
                  icon: Icons.folder_copy_outlined,
                  label: s.allDocuments,
                  selected: current == const AllItem(),
                  onTap: () => ref
                      .read(sidebarProvider.notifier)
                      .select(const AllItem()),
                ),
                if (ref.watch(aiEnabledProvider))
                  _Entry(
                    icon: Icons.auto_awesome_outlined,
                    label: s.askArchive,
                    selected: current == const ChatItem(),
                    onTap: () => ref
                        .read(sidebarProvider.notifier)
                        .select(const ChatItem()),
                  ),
                _Entry(
                  icon: Icons.delete_outline,
                  label: s.trash,
                  selected: current == const TrashItem(),
                  onTap: () => ref
                      .read(sidebarProvider.notifier)
                      .select(const TrashItem()),
                ),
                _Entry(
                  icon: Icons.pending_actions_outlined,
                  label: s.tasks,
                  badge: switch (ref.watch(openTaskCountProvider)) {
                    0 => null,
                    final n => '$n',
                  },
                  subtleBadge: true,
                  selected: current == const TasksItem(),
                  onTap: () => ref
                      .read(sidebarProvider.notifier)
                      .select(const TasksItem()),
                ),
                _Entry(
                  icon: Icons.tune,
                  label: s.manage,
                  selected: current == const ManageItem(),
                  onTap: () => ref
                      .read(sidebarProvider.notifier)
                      .select(const ManageItem()),
                ),
                if (ref.watch(clientProvider).info.isAdmin)
                  _Entry(
                    icon: Icons.admin_panel_settings_outlined,
                    label: s.admin,
                    selected: current == const AdminItem(),
                    onTap: () => ref
                        .read(sidebarProvider.notifier)
                        .select(const AdminItem()),
                  ),
                if (metaState.isLoading)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                if (metaState.hasError)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextButton.icon(
                      onPressed: () => ref.invalidate(metadataProvider),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text(s.retry),
                    ),
                  ),
                section(FilterKind.view, s.savedViews, [
                  for (final v in viewList)
                    _filter(
                      FilterKind.view,
                      v.id,
                      v.name,
                      current,
                      icon: Icons.bookmark_border,
                    ),
                ]),
                section(FilterKind.tag, s.tags, [
                  for (final t in meta.tagList)
                    _filter(
                      FilterKind.tag,
                      t.id,
                      t.name,
                      current,
                      dot: t.color,
                      count: t.documentCount,
                    ),
                ]),
                section(FilterKind.correspondent, s.correspondents, [
                  for (final o in meta.correspondentList)
                    _filter(
                      FilterKind.correspondent,
                      o.id,
                      o.name,
                      current,
                      icon: Icons.person_outline,
                      count: o.documentCount,
                    ),
                ]),
                section(FilterKind.documentType, s.documentTypes, [
                  for (final o in meta.documentTypeList)
                    _filter(
                      FilterKind.documentType,
                      o.id,
                      o.name,
                      current,
                      icon: Icons.description_outlined,
                      count: o.documentCount,
                    ),
                ]),
                section(FilterKind.storagePath, s.storagePaths, [
                  for (final o in meta.storagePathList)
                    _filter(
                      FilterKind.storagePath,
                      o.id,
                      o.name,
                      current,
                      icon: Icons.folder_outlined,
                      count: o.documentCount,
                    ),
                ]),
              ],
            ),
          ),
          const UpdateBanner(),
          const ServerUpdateBanner(),
          const UploadStatusTile(),
          Divider(height: 1, color: surfaces.hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3FA66B),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MenuAnchor(
                    alignmentOffset: const Offset(0, -4),
                    menuChildren: serverMenuEntries(
                      context,
                      ref,
                      client.baseUrl,
                    ),
                    builder: (context, c, child) => InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => c.isOpen ? c.close() : c.open(),
                      child: child,
                    ),
                    child: Tooltip(
                      message:
                          '${client.baseUrl}\nPaperless-ngx ${client.info.version} · API ${client.info.apiVersion}',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            serverLabel(client.baseUrl),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (client.info.username != null)
                            Text(
                              client.info.username!,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: surfaces.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                ToolButton(
                  icon: Icons.keyboard_double_arrow_left,
                  tooltip: s.collapseSidebar,
                  onPressed: () =>
                      ref.read(slimSidebarProvider.notifier).toggle(),
                ),
                ToolButton(
                  icon: Icons.settings_outlined,
                  tooltip: s.settings,
                  onPressed: () => showSettings(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filter(
    FilterKind kind,
    int id,
    String label,
    SidebarItem current, {
    IconData? icon,
    Color? dot,
    int? count,
  }) {
    final item = FilterItem(kind, id);
    return _Entry(
      icon: icon,
      dot: dot,
      label: label,
      badge: count != null && count > 0 ? '$count' : null,
      subtleBadge: true,
      selected: current == item,
      onTap: () => ref.read(sidebarProvider.notifier).select(item),
      onContext: (pos) => _contextMenu(pos, kind, id),
    );
  }

  /// Rechtsklick auf einen Eintrag: Bearbeiten / Löschen.
  Future<void> _contextMenu(Offset pos, FilterKind kind, int id) async {
    final s = context.s;
    final meta = ref.read(metaProvider);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final r = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        pos & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(value: 'edit', child: Text(s.edit)),
        PopupMenuItem(value: 'delete', child: Text(s.delete)),
      ],
    );
    if (r == null || !mounted) return;
    if (kind == FilterKind.view) {
      final v = meta.savedViews.where((v) => v.id == id).firstOrNull;
      if (v == null) return;
      if (r == 'delete') {
        await deleteViewFlow(context, ref, v);
      } else {
        final res = await showViewDialog(
          context,
          title: s.rename.replaceAll(' …', ''),
          name: v.name,
          sidebar: v.showInSidebar,
        );
        if (res != null) {
          try {
            await ref.read(metadataProvider.notifier).saveView(id, {
              'name': res.name,
              'show_in_sidebar': res.sidebar,
            });
          } catch (e) {
            if (mounted) showMessage(context, errorText(s, e), error: true);
          }
        }
      }
      return;
    }
    final objKind = switch (kind) {
      FilterKind.tag => ObjectKind.tag,
      FilterKind.correspondent => ObjectKind.correspondent,
      FilterKind.documentType => ObjectKind.documentType,
      _ => ObjectKind.storagePath,
    };
    final tag = kind == FilterKind.tag ? meta.tags[id] : null;
    final named = switch (kind) {
      FilterKind.correspondent => meta.correspondents[id],
      FilterKind.documentType => meta.documentTypes[id],
      FilterKind.storagePath => meta.storagePaths[id],
      _ => null,
    };
    if (tag == null && named == null) return;
    if (r == 'delete') {
      await deleteObjectFlow(
        context,
        ref,
        objKind,
        id,
        tag?.name ?? named!.name,
        tag?.documentCount ?? named!.documentCount,
      );
    } else {
      await editObject(context, ref, objKind, tag: tag, named: named);
    }
  }
}

class _Entry extends StatelessWidget {
  final IconData? icon;
  final Color? dot;
  final String label;
  final String? badge;
  final bool subtleBadge;
  final bool selected;
  final VoidCallback onTap;
  final void Function(Offset globalPosition)? onContext;

  const _Entry({
    this.icon,
    this.dot,
    required this.label,
    this.badge,
    this.subtleBadge = false,
    required this.selected,
    required this.onTap,
    this.onContext,
  });

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? surfaces.selectionText : null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0.5),
      child: Material(
        color: selected ? surfaces.selection : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: onTap,
          onSecondaryTapUp: onContext == null
              ? null
              : (d) => onContext!(d.globalPosition),
          child: SizedBox(
            height: 30,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  if (dot != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  else if (icon != null)
                    Icon(icon, size: 18, color: fg ?? surfaces.muted),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: fg,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (badge != null)
                    subtleBadge
                        ? Text(
                            badge!,
                            style: TextStyle(
                              fontSize: 11,
                              color: fg ?? surfaces.muted,
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 11,
                                color: scheme.onPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Titel der aktuellen Ansicht (für den Listenkopf).
String sidebarTitle(BuildContext context, SidebarItem item, Metadata meta) {
  final s = context.s;
  return switch (item) {
    InboxItem() => s.inbox,
    AllItem() => s.allDocuments,
    ChatItem() => s.askArchive,
    TrashItem() => s.trash,
    DashboardItem() => s.dashboard,
    TasksItem() => s.tasks,
    AdminItem() => s.admin,
    ManageItem() => s.manage,
    FilterItem(kind: FilterKind.view, :final id) =>
      meta.savedViews.where((v) => v.id == id).firstOrNull?.name ??
          s.savedViews,
    FilterItem(kind: FilterKind.tag, :final id) =>
      meta.tags[id]?.name ?? s.tags,
    FilterItem(kind: FilterKind.correspondent, :final id) =>
      meta.correspondents[id]?.name ?? s.correspondents,
    FilterItem(kind: FilterKind.documentType, :final id) =>
      meta.documentTypes[id]?.name ?? s.documentTypes,
    FilterItem(kind: FilterKind.storagePath, :final id) =>
      meta.storagePaths[id]?.name ?? s.storagePaths,
  };
}

// Für Tag-Farbpunkt im Listenkopf.
Tag? sidebarTag(SidebarItem item, Metadata meta) =>
    item is FilterItem && item.kind == FilterKind.tag
    ? meta.tags[item.id]
    : null;

/// Schmale Seitenleiste: nur Symbole mit Tooltip.
class _SlimSidebar extends ConsumerWidget {
  final SidebarItem current;
  final int? inbox;
  const _SlimSidebar({required this.current, required this.inbox});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final tasks = ref.watch(openTaskCountProvider);
    final entries = <(IconData, String, SidebarItem, int)>[
      (Icons.space_dashboard_outlined, s.dashboard, const DashboardItem(), 0),
      (Icons.inbox_outlined, s.inbox, const InboxItem(), inbox ?? 0),
      (Icons.folder_copy_outlined, s.allDocuments, const AllItem(), 0),
      if (ref.watch(aiEnabledProvider))
        (Icons.auto_awesome_outlined, s.askArchive, const ChatItem(), 0),
      (Icons.delete_outline, s.trash, const TrashItem(), 0),
      (Icons.pending_actions_outlined, s.tasks, const TasksItem(), tasks),
      (Icons.tune, s.manage, const ManageItem(), 0),
      if (ref.watch(clientProvider).info.isAdmin)
        (Icons.admin_panel_settings_outlined, s.admin, const AdminItem(), 0),
    ];

    Widget button(
      IconData icon,
      String tip,
      VoidCallback onTap, {
      bool selected = false,
      int badge = 0,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Tooltip(
          message: tip,
          preferBelow: false,
          child: Material(
            color: selected ? surfaces.selection : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: SizedBox(
                width: 40,
                height: 36,
                child: Center(
                  child: Badge(
                    isLabelVisible: badge > 0,
                    label: Text('$badge'),
                    offset: const Offset(6, -6),
                    child: Icon(
                      icon,
                      size: 19,
                      color: selected ? surfaces.selectionText : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: kSlimSidebarWidth,
      color: surfaces.sidebar,
      child: Column(
        children: [
          SizedBox(height: kTitlebarInset),
          // Eingeklappt: ganz oben nur das Logo.
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 12),
            child: _LogoMark(size: 32),
          ),
          Tooltip(
            message: s.upload,
            child: IconButton.filled(
              onPressed: () => pickAndUpload(context, ref),
              icon: const Icon(Icons.upload_file_outlined, size: 19),
              style: IconButton.styleFrom(backgroundColor: scheme.primary),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                for (final (icon, label, item, badge) in entries)
                  Center(
                    child: button(
                      icon,
                      label,
                      () => ref.read(sidebarProvider.notifier).select(item),
                      selected: current == item,
                      badge: badge,
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: surfaces.hairline),
          const SizedBox(height: 4),
          button(
            Icons.keyboard_double_arrow_right,
            s.expandSidebar,
            () => ref.read(slimSidebarProvider.notifier).toggle(),
          ),
          button(
            Icons.settings_outlined,
            s.settings,
            () => showSettings(context),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Kopf der Seitenleiste: Logo und Name in einer Zeile.
/// Eigenes Server-Logo (falls vorhanden), sonst das App-Symbol; breite Logos
/// mit Schriftzug stehen allein, schmale bekommen den Titel daneben.
class _SidebarHeader extends ConsumerWidget {
  const _SidebarHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logo = ref.watch(serverLogoProvider).value;
    final aspect = ref.watch(serverLogoAspectProvider).value ?? 1;
    final title = ref.watch(clientProvider).appTitle ?? 'Paperless Desk';
    final wide = logo != null && aspect > 1.8;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 12),
      child: SizedBox(
        height: 36,
        child: wide
            ? const ServerLogo(height: 34)
            : Row(
                children: [
                  const _LogoMark(size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Quadratisches Logo: eigenes Server-Logo (wenn nicht breit), sonst App-Symbol.
class _LogoMark extends ConsumerWidget {
  final double size;
  const _LogoMark({required this.size});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logo = ref.watch(serverLogoProvider).value;
    final aspect = ref.watch(serverLogoAspectProvider).value ?? 1;
    if (logo != null && aspect <= 1.8) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size / 4),
        child: ServerLogo(height: size, maxWidth: size * 1.8),
      );
    }
    return AppMark(size: size, brightness: Theme.of(context).brightness);
  }
}
