import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/shortcuts.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';

String shortcutLabel(S s, ShortcutAction a) => switch (a) {
  ShortcutAction.palette => s.scPalette,
  ShortcutAction.search => s.scSearch,
  ShortcutAction.upload => s.uploadFiles,
  ShortcutAction.askArchive => s.askArchive,
  ShortcutAction.settings => s.settings,
  ShortcutAction.reload => s.reload,
  ShortcutAction.save => s.scSave,
  ShortcutAction.inspector => s.inspector,
  ShortcutAction.selectAll => s.scSelectAll,
  ShortcutAction.next => s.scNext,
  ShortcutAction.previous => s.scPrevious,
  ShortcutAction.markDone => s.doneShort,
  ShortcutAction.delete => s.delete,
};

/// Liste aller Kürzel – antippen, neue Kombination drücken.
class ShortcutSettings extends ConsumerWidget {
  const ShortcutSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final map = ref.watch(shortcutsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in ShortcutAction.values)
          InkWell(
            onTap: () => _record(context, ref, a),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      shortcutLabel(s, a),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: surfaces.sidebar,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: surfaces.hairline),
                    ),
                    child: Text(
                      map[a]?.label() ?? s.scNone,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: map[a] == null ? surfaces.muted : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.edit_outlined, size: 15, color: surfaces.muted),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.scHint,
                  style: TextStyle(fontSize: 11.5, color: surfaces.muted),
                ),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(shortcutsProvider.notifier).resetAll(),
                child: Text(s.scResetAll),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _record(
    BuildContext context,
    WidgetRef ref,
    ShortcutAction a,
  ) async {
    final r = await showDialog<(KeyCombo?,)>(
      context: context,
      builder: (_) =>
          _RecordDialog(action: a, current: ref.read(shortcutsProvider)[a]),
    );
    if (r == null) return;
    final map = ref.read(shortcutsProvider);
    final taken = r.$1 == null
        ? null
        : map.entries
              .where((e) => e.key != a && e.value == r.$1)
              .firstOrNull
              ?.key;
    await ref.read(shortcutsProvider.notifier).set(a, r.$1);
    if (taken != null && context.mounted) {
      final s = context.s;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.scMoved(r.$1!.label(), shortcutLabel(s, taken))),
        ),
      );
    }
  }
}

class _RecordDialog extends StatefulWidget {
  final ShortcutAction action;
  final KeyCombo? current;
  const _RecordDialog({required this.action, required this.current});
  @override
  State<_RecordDialog> createState() => _RecordDialogState();
}

class _RecordDialogState extends State<_RecordDialog> {
  KeyCombo? _combo;
  final _focus = FocusNode();

  static final _modifiers = {
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.fn,
  };

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.handled;
    final key = e.logicalKey;
    if (_modifiers.contains(key)) return KeyEventResult.handled;
    final k = HardwareKeyboard.instance;
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    final primary = mac ? k.isMetaPressed : k.isControlPressed;
    if (key == LogicalKeyboardKey.escape &&
        !primary &&
        !k.isAltPressed &&
        !k.isShiftPressed) {
      Navigator.pop(context);
      return KeyEventResult.handled;
    }
    setState(
      () => _combo = KeyCombo(
        key,
        primary: primary,
        shift: k.isShiftPressed,
        alt: k.isAltPressed,
      ),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final shown = _combo ?? widget.current;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: AlertDialog(
        title: Text(shortcutLabel(s, widget.action)),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.scPress,
                style: TextStyle(color: surfaces.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: surfaces.sidebar,
                  borderRadius: BorderRadius.circular(kRadius),
                  border: Border.all(
                    color: _combo != null
                        ? Theme.of(context).colorScheme.accentText
                        : surfaces.hairline,
                  ),
                ),
                child: Text(
                  shown?.label() ?? s.scNone,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, (null,)),
            child: Text(s.scRemove),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: _combo == null
                ? null
                : () => Navigator.pop(context, (_combo,)),
            child: Text(s.save),
          ),
        ],
      ),
    );
  }
}
