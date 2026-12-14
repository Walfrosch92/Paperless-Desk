import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings_more.dart';

import '../../core/api/models.dart';
import '../../core/state/chat.dart';
import '../../core/state/documents.dart';
import '../../core/state/session.dart';
import '../admin/admin_strings.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import '../settings/settings_dialog.dart';
import '../upload/upload_actions.dart';

/// Befehlspalette (⌘/Strg+K): Dokumente, Tags, Korrespondenten … finden
/// und Befehle ausführen.
Future<void> showCommandPalette(BuildContext context) => showGeneralDialog(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'palette',
  barrierColor: Colors.black.withValues(alpha: 0.25),
  transitionDuration: const Duration(milliseconds: 120),
  pageBuilder: (_, _, _) => const _Palette(),
  transitionBuilder: (_, a, _, child) => FadeTransition(
    opacity: a,
    child: ScaleTransition(
      scale: Tween(begin: 0.98, end: 1.0).animate(a),
      child: child,
    ),
  ),
);

class _Hit {
  final IconData? icon;
  final Color? dot;
  final String label;
  final String? sub;
  final String group;
  final Widget? leading;
  final void Function(BuildContext, WidgetRef) run;
  const _Hit({
    this.icon,
    this.dot,
    this.leading,
    required this.label,
    this.sub,
    required this.group,
    required this.run,
  });
}

class _Palette extends ConsumerStatefulWidget {
  const _Palette();

  @override
  ConsumerState<_Palette> createState() => _PaletteState();
}

class _PaletteState extends ConsumerState<_Palette> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  GlobalSearchResult? _result;
  bool _loading = false;
  int _cursor = 0;
  int _seq = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    setState(() => _cursor = 0);
    _debounce?.cancel();
    if (v.trim().length < 2) {
      setState(() {
        _result = null;
        _loading = false;
      });
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 220),
      () => _search(v.trim()),
    );
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    setState(() => _loading = true);
    try {
      final r = await ref.read(clientProvider).globalSearch(q);
      if (mounted && seq == _seq) setState(() => _result = r);
    } catch (_) {
      if (mounted && seq == _seq)
        setState(() => _result = const GlobalSearchResult());
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  List<_Hit> _hits(S s) {
    final q = _ctrl.text.trim().toLowerCase();
    void go(WidgetRef ref, SidebarItem item) =>
        ref.read(sidebarProvider.notifier).select(item);

    final commands =
        <_Hit>[
              _Hit(
                icon: Icons.upload_file_outlined,
                label: s.uploadFiles,
                group: s.commands,
                run: (c, r) => pickAndUpload(c, r),
              ),
              _Hit(
                icon: Icons.inbox_outlined,
                label: s.inbox,
                group: s.commands,
                run: (_, r) => go(r, const InboxItem()),
              ),
              _Hit(
                icon: Icons.folder_copy_outlined,
                label: s.allDocuments,
                group: s.commands,
                run: (_, r) => go(r, const AllItem()),
              ),
              _Hit(
                icon: Icons.search,
                label: q.isEmpty
                    ? s.searchFulltext
                    : s.fulltextFor(_ctrl.text.trim()),
                group: s.commands,
                run: (_, r) {
                  go(r, const AllItem());
                  r.read(searchProvider.notifier).set(_ctrl.text.trim());
                },
              ),
              if (ref.read(aiEnabledProvider))
                _Hit(
                  icon: Icons.auto_awesome_outlined,
                  label: s.askArchive,
                  group: s.commands,
                  run: (_, r) => go(r, const ChatItem()),
                ),
              if (ref.read(clientProvider).info.isAdmin)
                _Hit(
                  icon: Icons.admin_panel_settings_outlined,
                  label: s.admin,
                  group: s.commands,
                  run: (_, r) => go(r, const AdminItem()),
                ),
              _Hit(
                icon: Icons.space_dashboard_outlined,
                label: s.dashboard,
                group: s.commands,
                run: (_, r) => go(r, const DashboardItem()),
              ),
              _Hit(
                icon: Icons.pending_actions_outlined,
                label: '${s.tasks} & ${s.logs}',
                group: s.commands,
                run: (_, r) => go(r, const TasksItem()),
              ),
              _Hit(
                icon: Icons.tune,
                label: s.manage,
                group: s.commands,
                run: (_, r) => go(r, const ManageItem()),
              ),
              _Hit(
                icon: Icons.delete_outline,
                label: s.trash,
                group: s.commands,
                run: (_, r) => go(r, const TrashItem()),
              ),
              _Hit(
                icon: Icons.settings_outlined,
                label: s.settings,
                group: s.commands,
                run: (c, _) => showSettings(c),
              ),
            ]
            .where(
              (h) =>
                  q.isEmpty ||
                  h.label.toLowerCase().contains(q) ||
                  h.icon == Icons.search,
            )
            .toList();

    final r = _result;
    if (r == null) return commands;
    return [
      for (final d in r.documents)
        _Hit(
          leading: DocThumb(d.id, width: 22, height: 28, radius: 3),
          label: d.title,
          sub: formatDate(context, d.created),
          group: s.documents,
          run: (_, ref) {
            go(ref, const AllItem());
            ref.read(selectionProvider.notifier).only(d.id);
          },
        ),
      for (final t in r.tags)
        _Hit(
          dot: t.color,
          label: t.name,
          group: s.tags,
          run: (_, ref) => go(ref, FilterItem(FilterKind.tag, t.id)),
        ),
      for (final o in r.correspondents)
        _Hit(
          icon: Icons.person_outline,
          label: o.name,
          group: s.correspondents,
          run: (_, ref) => go(ref, FilterItem(FilterKind.correspondent, o.id)),
        ),
      for (final o in r.documentTypes)
        _Hit(
          icon: Icons.description_outlined,
          label: o.name,
          group: s.documentTypes,
          run: (_, ref) => go(ref, FilterItem(FilterKind.documentType, o.id)),
        ),
      for (final o in r.storagePaths)
        _Hit(
          icon: Icons.folder_outlined,
          label: o.name,
          group: s.storagePaths,
          run: (_, ref) => go(ref, FilterItem(FilterKind.storagePath, o.id)),
        ),
      for (final o in r.others)
        _Hit(
          icon: switch (o.group) {
            'saved_views' => Icons.bookmark_border,
            'custom_fields' => Icons.dashboard_customize_outlined,
            'users' => Icons.person_outline,
            'groups' => Icons.group_outlined,
            'mail_accounts' => Icons.alternate_email,
            'mail_rules' => Icons.rule,
            _ => Icons.account_tree_outlined,
          },
          label: o.name,
          group: s.gsGroup(o.group),
          run: (_, ref) => go(
            ref,
            switch (o.group) {
              'saved_views' => FilterItem(FilterKind.view, o.id),
              'custom_fields' => const ManageItem(),
              _ => const AdminItem(),
            },
          ),
        ),
      ...commands,
    ];
  }

  void _run(_Hit h) {
    final nav = Navigator.of(context);
    final ctx = nav.context;
    nav.pop();
    h.run(ctx, ref);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final hits = _hits(s);
    if (_cursor >= hits.length) _cursor = hits.isEmpty ? 0 : hits.length - 1;

    final rows = <Widget>[];
    String? group;
    for (var i = 0; i < hits.length; i++) {
      final h = hits[i];
      if (h.group != group) {
        group = h.group;
        rows.add(SectionLabel(group));
      }
      final on = i == _cursor;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Material(
            color: on ? surfaces.selection : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _run(h),
              onHover: (v) {
                if (v) setState(() => _cursor = i);
              },
              child: SizedBox(
                height: 36,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Center(
                          child:
                              h.leading ??
                              (h.dot != null
                                  ? Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: h.dot,
                                        shape: BoxShape.circle,
                                      ),
                                    )
                                  : Icon(
                                      h.icon,
                                      size: 18,
                                      color: on
                                          ? surfaces.selectionText
                                          : surfaces.muted,
                                    )),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          h.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: on ? surfaces.selectionText : null,
                          ),
                        ),
                      ),
                      if (h.sub != null)
                        Text(
                          h.sub!,
                          style: TextStyle(fontSize: 12, color: surfaces.muted),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: const Alignment(0, -0.6),
      child: Material(
        color: Theme.of(context).dialogTheme.backgroundColor,
        elevation: 24,
        shadowColor: Colors.black54,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 620,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Focus(
                onKeyEvent: (_, e) {
                  if (e is! KeyDownEvent && e is! KeyRepeatEvent)
                    return KeyEventResult.ignored;
                  if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
                    setState(
                      () => _cursor = (_cursor + 1).clamp(0, hits.length - 1),
                    );
                    return KeyEventResult.handled;
                  }
                  if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
                    setState(
                      () => _cursor = (_cursor - 1).clamp(0, hits.length - 1),
                    );
                    return KeyEventResult.handled;
                  }
                  if (e.logicalKey == LogicalKeyboardKey.enter &&
                      hits.isNotEmpty) {
                    _run(hits[_cursor]);
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: TextField(
                  controller: _ctrl,
                  autofocus: true,
                  onChanged: _onChanged,
                  style: const TextStyle(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: s.paletteHint,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _loading
                        ? Padding(
                            padding: const EdgeInsets.all(14),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: scheme.accentText,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              Divider(height: 1, color: surfaces.hairline),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: hits.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          s.noMatches,
                          style: TextStyle(color: surfaces.muted),
                        ),
                      )
                    : ListView(
                        controller: _scroll,
                        shrinkWrap: true,
                        padding: const EdgeInsets.only(bottom: 8),
                        children: rows,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
