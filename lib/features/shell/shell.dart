import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/desktop.dart';
import '../../core/platform/incoming_files.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/shortcuts.dart';
import '../../design/theme.dart';
import '../../shared/widgets.dart';
import '../chat/chat_panel.dart';
import '../manage/manage_page.dart';
import '../admin/admin_page.dart';
import '../dashboard/dashboard_page.dart';
import '../tasks/tasks_page.dart';
import '../trash/trash_page.dart';
import '../documents/detail_pane.dart';
import '../documents/document_actions.dart';
import '../documents/document_list.dart';
import '../documents/metadata_editor.dart';
import '../documents/unsaved_changes.dart';
import '../../core/platform/tray.dart';
import '../search/command_palette.dart';
import '../settings/settings_dialog.dart';
import '../upload/upload_actions.dart';
import '../upload/upload_status.dart';
import 'sidebar.dart';
import 'update_banner.dart';

/// Hauptfenster: Seitenleiste | Liste | Vorschau + Inspektor.
/// Unter 1100 px Breite: Liste und Detail teilen sich den Platz (Detail mit
/// Zurück-Knopf).
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  StreamSubscription<List<String>>? _incoming;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final early = await IncomingFiles.instance.takePending();
      if (early.isNotEmpty && mounted) quickUpload(context, ref, early);
      _incoming = IncomingFiles.instance.stream.listen((paths) {
        if (mounted) quickUpload(context, ref, paths);
      });
      Future.delayed(
        const Duration(seconds: 3),
        () => ref.read(updateProvider.notifier).checkInBackground(),
      );
    });
  }

  @override
  void dispose() {
    _incoming?.cancel();
    super.dispose();
  }

  /// Dokument wechseln/schließen – bei ungespeicherten Änderungen erst fragen.
  void _guarded(VoidCallback change) {
    if (UnsavedChanges.instance.dirty.isEmpty) return change();
    confirmLeaveDocument(context).then((ok) {
      if (ok && mounted) change();
    });
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent)
      return KeyEventResult.ignored;
    final key = e.logicalKey;
    final sel = ref.read(selectionProvider);
    final selection = ref.read(selectionProvider.notifier);
    final typing = isTyping();

    final action = ref.read(shortcutsProvider.notifier).match(key);
    if (action != null) {
      final combo = ref.read(shortcutsProvider)[action]!;
      // Kürzel ohne ⌘/Strg/Alt nicht auslösen, während getippt wird.
      if (typing && !combo.hasModifier) return KeyEventResult.ignored;
      switch (action) {
        case ShortcutAction.palette:
          showCommandPalette(context);
        case ShortcutAction.search:
          listSearchFocus.requestFocus();
        case ShortcutAction.upload:
          pickAndUpload(context, ref);
        case ShortcutAction.settings:
          showSettings(context);
        case ShortcutAction.reload:
          ref.invalidate(documentListProvider);
          ref.invalidate(metadataProvider);
          ref.invalidate(inboxCountProvider);
        case ShortcutAction.askArchive:
          ref.read(sidebarProvider.notifier).select(const ChatItem());
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => archiveChatFocus.requestFocus(),
          );
        case ShortcutAction.save:
          saveMetadataIntent.value++;
        case ShortcutAction.inspector:
          ref.read(layoutProvider.notifier).toggleInspector();
        case ShortcutAction.selectAll:
          if (typing) return KeyEventResult.ignored;
          selection.selectAll();
        case ShortcutAction.next:
          _guarded(() => selection.move(1));
        case ShortcutAction.previous:
          _guarded(() => selection.move(-1));
        case ShortcutAction.markDone:
          if (sel.ids.isEmpty) return KeyEventResult.ignored;
          DocumentActions(context, ref).markDone(sel.ids.toList());
        case ShortcutAction.delete:
          if (typing || sel.ids.isEmpty) return KeyEventResult.ignored;
          DocumentActions(context, ref).delete(sel.ids.toList());
      }
      return KeyEventResult.handled;
    }

    if (typing || isPrimaryModifierPressed()) return KeyEventResult.ignored;

    // Entf löscht immer, Pfeiltasten blättern immer.
    if (key == LogicalKeyboardKey.delete && sel.ids.isNotEmpty) {
      DocumentActions(context, ref).delete(sel.ids.toList());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _guarded(() => selection.move(1));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _guarded(() => selection.move(-1));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && sel.ids.isNotEmpty) {
      _guarded(selection.clear);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    final layout = ref.watch(layoutProvider);
    final hasSelection = ref.watch(
      selectionProvider.select((s) => s.ids.isNotEmpty),
    );
    final item = ref.watch(sidebarProvider);

    return Scaffold(
      body: DeskTray(
        onUpload: () => pickAndUpload(context, ref),
        onScan: () => scanAndUpload(context, ref),
        onQuickSearch: () => showCommandPalette(context),
        child: DesktopServices(
          onQuickSearch: () => showCommandPalette(context),
          onOpenDocument: (id) => openDocumentInMain(ref, id),
          child: WindowDropZone(
            child: Focus(
              focusNode: shellFocus,
              autofocus: true,
              onKeyEvent: _onKey,
              child: LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth >= 1100;
                  final listWidth = layout.listWidth.clamp(
                    300.0,
                    c.maxWidth * 0.45,
                  );
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Sidebar(),
                      VerticalDivider(width: 1, color: surfaces.hairline),
                      if (isPageItem(item))
                        Expanded(
                          child: switch (item) {
                            DashboardItem() => const DashboardPage(),
                            TasksItem() => const TasksPage(),
                            AdminItem() => const AdminPage(),
                            TrashItem() => const TrashPage(),
                            ManageItem() => const ManagePage(),
                            _ => const ArchiveChatPage(),
                          },
                        )
                      else if (wide) ...[
                        SizedBox(
                          width: listWidth,
                          child: const DocumentListPane(),
                        ),
                        _Splitter(
                          onDrag: (dx) => ref
                              .read(layoutProvider.notifier)
                              .setListWidth(
                                (listWidth + dx).clamp(
                                  300.0,
                                  c.maxWidth * 0.45,
                                ),
                              ),
                        ),
                        const Expanded(child: DetailPane()),
                      ] else
                        Expanded(
                          child: hasSelection
                              ? DetailPane(
                                  onBack: () => _guarded(
                                    ref.read(selectionProvider.notifier).clear,
                                  ),
                                )
                              : const DocumentListPane(),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ziehbare Trennlinie zwischen Liste und Detail.
class _Splitter extends StatefulWidget {
  final ValueChanged<double> onDrag;
  const _Splitter({required this.onDrag});

  @override
  State<_Splitter> createState() => _SplitterState();
}

class _SplitterState extends State<_Splitter> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => widget.onDrag(d.delta.dx),
        child: SizedBox(
          width: 5,
          child: Center(
            child: Container(
              width: _hover ? 3 : 1,
              color: _hover
                  ? Theme.of(context).colorScheme.accentText
                  : surfaces.hairline,
            ),
          ),
        ),
      ),
    );
  }
}
