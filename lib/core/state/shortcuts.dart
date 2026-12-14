import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session.dart';

/// Alles, was sich per Tastenkürzel auslösen lässt.
enum ShortcutAction {
  palette,
  search,
  upload,
  askArchive,
  settings,
  reload,
  save,
  inspector,
  selectAll,
  next,
  previous,
  markDone,
  delete,
}

/// Eine Tastenkombination. [primary] = ⌘ (macOS) bzw. Strg (Windows).
class KeyCombo {
  final LogicalKeyboardKey key;
  final bool primary;
  final bool shift;
  final bool alt;
  const KeyCombo(
    this.key, {
    this.primary = false,
    this.shift = false,
    this.alt = false,
  });

  bool get hasModifier => primary || alt;

  String encode() =>
      '${primary ? 1 : 0}${shift ? 1 : 0}${alt ? 1 : 0}:${key.keyId}';

  static KeyCombo? decode(String s) {
    final i = s.indexOf(':');
    if (i != 3) return null;
    final key = LogicalKeyboardKey.findKeyByKeyId(
      int.tryParse(s.substring(4)) ?? -1,
    );
    if (key == null) return null;
    return KeyCombo(
      key,
      primary: s[0] == '1',
      shift: s[1] == '1',
      alt: s[2] == '1',
    );
  }

  /// Passt der Tastendruck (mit aktuell gehaltenen Umschalttasten)?
  bool matches(LogicalKeyboardKey pressed) {
    final k = HardwareKeyboard.instance;
    final prim = Platform.isMacOS ? k.isMetaPressed : k.isControlPressed;
    return pressed == key &&
        prim == primary &&
        k.isShiftPressed == shift &&
        k.isAltPressed == alt;
  }

  String label() {
    final mac = Platform.isMacOS;
    final parts = <String>[
      if (primary) mac ? '⌘' : 'Strg',
      if (alt) mac ? '⌥' : 'Alt',
      if (shift) mac ? '⇧' : 'Umschalt',
      _keyName(key),
    ];
    return mac ? parts.join() : parts.join('+');
  }

  static String _keyName(LogicalKeyboardKey k) {
    final mac = Platform.isMacOS;
    if (k == LogicalKeyboardKey.arrowUp) return '↑';
    if (k == LogicalKeyboardKey.arrowDown) return '↓';
    if (k == LogicalKeyboardKey.arrowLeft) return '←';
    if (k == LogicalKeyboardKey.arrowRight) return '→';
    if (k == LogicalKeyboardKey.backspace) return mac ? '⌫' : 'Rück';
    if (k == LogicalKeyboardKey.delete) return mac ? '⌦' : 'Entf';
    if (k == LogicalKeyboardKey.enter) return '↩';
    if (k == LogicalKeyboardKey.space) return 'Leertaste';
    if (k == LogicalKeyboardKey.comma) return ',';
    final l = k.keyLabel;
    return l.length == 1 ? l.toUpperCase() : l;
  }

  @override
  bool operator ==(Object o) =>
      o is KeyCombo &&
      o.key == key &&
      o.primary == primary &&
      o.shift == shift &&
      o.alt == alt;
  @override
  int get hashCode => Object.hash(key, primary, shift, alt);
}

/// Tasten, die nur als Kombination mit ⌘/Strg/Alt erlaubt sind, weil sie
/// sonst beim Tippen stören würden – einzelne Buchstaben gehen trotzdem,
/// werden aber in Textfeldern ignoriert.
Map<ShortcutAction, KeyCombo> defaultShortcuts() {
  final mac = Platform.isMacOS;
  return {
    ShortcutAction.palette: const KeyCombo(
      LogicalKeyboardKey.keyK,
      primary: true,
    ),
    ShortcutAction.search: const KeyCombo(
      LogicalKeyboardKey.keyF,
      primary: true,
    ),
    ShortcutAction.upload: const KeyCombo(
      LogicalKeyboardKey.keyO,
      primary: true,
    ),
    ShortcutAction.askArchive: const KeyCombo(
      LogicalKeyboardKey.keyJ,
      primary: true,
    ),
    ShortcutAction.settings: const KeyCombo(
      LogicalKeyboardKey.comma,
      primary: true,
    ),
    ShortcutAction.reload: const KeyCombo(
      LogicalKeyboardKey.keyR,
      primary: true,
    ),
    ShortcutAction.save: const KeyCombo(LogicalKeyboardKey.keyS, primary: true),
    ShortcutAction.inspector: const KeyCombo(
      LogicalKeyboardKey.keyI,
      primary: true,
    ),
    ShortcutAction.selectAll: const KeyCombo(
      LogicalKeyboardKey.keyA,
      primary: true,
    ),
    ShortcutAction.next: const KeyCombo(LogicalKeyboardKey.keyJ),
    ShortcutAction.previous: const KeyCombo(LogicalKeyboardKey.keyK),
    ShortcutAction.markDone: const KeyCombo(LogicalKeyboardKey.keyE),
    ShortcutAction.delete: mac
        ? const KeyCombo(LogicalKeyboardKey.backspace, primary: true)
        : const KeyCombo(LogicalKeyboardKey.delete),
  };
}

class ShortcutsNotifier extends Notifier<Map<ShortcutAction, KeyCombo?>> {
  @override
  Map<ShortcutAction, KeyCombo?> build() {
    final map = <ShortcutAction, KeyCombo?>{...defaultShortcuts()};
    final raw = ref.read(configProvider).shortcuts;
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        for (final a in ShortcutAction.values) {
          if (!j.containsKey(a.name)) continue;
          final v = j[a.name];
          map[a] = v == null ? null : KeyCombo.decode('$v') ?? map[a];
        }
      } catch (_) {}
    }
    return map;
  }

  Future<void> _persist() => ref
      .read(configProvider)
      .setShortcuts(
        jsonEncode({
          for (final e in state.entries) e.key.name: e.value?.encode(),
        }),
      );

  /// Setzt ein Kürzel; eine andere Aktion mit derselben Kombination verliert ihres.
  Future<void> set(ShortcutAction a, KeyCombo? c) async {
    final next = {...state};
    if (c != null) {
      for (final e in state.entries) {
        if (e.key != a && e.value == c) next[e.key] = null;
      }
    }
    next[a] = c;
    state = next;
    await _persist();
  }

  Future<void> resetAll() async {
    state = {...defaultShortcuts()};
    await _persist();
  }

  /// Welche Aktion gehört zu diesem Tastendruck?
  ShortcutAction? match(LogicalKeyboardKey key) {
    for (final e in state.entries) {
      if (e.value?.matches(key) ?? false) return e.key;
    }
    return null;
  }
}

final shortcutsProvider =
    NotifierProvider<ShortcutsNotifier, Map<ShortcutAction, KeyCombo?>>(
      ShortcutsNotifier.new,
    );
