import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/incoming_files.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../design/theme.dart';
import '../../shared/widgets.dart';
import '../chat/chat_panel.dart';
import '../manage/manage_page.dart';
import '../trash/trash_page.dart';
import '../documents/detail_pane.dart';
import '../documents/document_actions.dart';
import '../documents/document_list.dart';
import '../documents/metadata_editor.dart';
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
      Future.delayed(const Duration(seconds: 3),
          () => ref.read(updateProvider.notifier).checkInBackground());
    });
  }

  @override
  void dispose() {
    _incoming?.cancel();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    final mod = isPrimaryModifierPressed();
    final sel = ref.read(selectionProvider);
    final selection = ref.read(selectionProvider.notifier);

    if (mod) {
      if (key == LogicalKeyboardKey.keyK) {
        showCommandPalette(context);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyF) {
        listSearchFocus.requestFocus();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyO) {
        pickAndUpload(context, ref);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.comma) {
        showSettings(context);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyR) {
        ref.invalidate(documentListProvider);
        ref.invalidate(metadataProvider);
        ref.invalidate(inboxCountProvider);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyJ) {
        ref.read(sidebarProvider.notifier).select(const ChatItem());
        WidgetsBinding.instance.addPostFrameCallback((_) => archiveChatFocus.requestFocus());
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyS) {
        saveMetadataIntent.value++;
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyI) {
        ref.read(layoutProvider.notifier).toggleInspector();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyA && !isTyping()) {
        selection.selectAll();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.backspace && isMac && !isTyping() && sel.ids.isNotEmpty) {
        DocumentActions(context, ref).delete(sel.ids.toList());
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (isTyping()) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyJ) {
      selection.move(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyK) {
      selection.move(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyE && sel.ids.isNotEmpty) {
      DocumentActions(context, ref).markDone(sel.ids.toList());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete && sel.ids.isNotEmpty) {
      DocumentActions(context, ref).delete(sel.ids.toList());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && sel.ids.isNotEmpty) {
      selection.clear();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    final layout = ref.watch(layoutProvider);
    final hasSelection = ref.watch(selectionProvider.select((s) => s.ids.isNotEmpty));
    final item = ref.watch(sidebarProvider);

    return Scaffold(
      body: WindowDropZone(
        child: Focus(
          focusNode: shellFocus,
          autofocus: true,
          onKeyEvent: _onKey,
          child: LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth >= 1100;
            final listWidth = layout.listWidth.clamp(300.0, c.maxWidth * 0.45);
            return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Sidebar(),
              VerticalDivider(width: 1, color: surfaces.hairline),
              if (isPageItem(item))
                Expanded(
                  child: switch (item) {
                    TrashItem() => const TrashPage(),
                    ManageItem() => const ManagePage(),
                    _ => const ArchiveChatPage(),
                  },
                )
              else if (wide) ...[
                SizedBox(width: listWidth, child: const DocumentListPane()),
                _Splitter(
                  onDrag: (dx) => ref
                      .read(layoutProvider.notifier)
                      .setListWidth((listWidth + dx).clamp(300.0, c.maxWidth * 0.45)),
                ),
                const Expanded(child: DetailPane()),
              ] else
                Expanded(
                  child: hasSelection
                      ? DetailPane(
                          onBack: () => ref.read(selectionProvider.notifier).clear())
                      : const DocumentListPane(),
                ),
            ]);
          }),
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
              color: _hover ? Theme.of(context).colorScheme.primary : surfaces.hairline,
            ),
          ),
        ),
      ),
    );
  }
}
