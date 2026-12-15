import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/models.dart';
import '../core/state/metadata.dart';
import '../design/theme.dart';
import '../l10n/strings.dart';
import '../l10n/strings_more.dart';
import 'widgets.dart';

class PickerEntry {
  final int id;
  final String name;
  final Color? color;
  final int? count;
  /// Statt der Anzahl angezeigt, z. B. „3 von 5“ bei Mehrfachauswahl.
  final String? note;
  const PickerEntry(this.id, this.name, {this.color, this.count, this.note});
}

/// Durchsuchbare Auswahl als kompakter Dialog. Einzel- oder Mehrfachauswahl,
/// optional mit „… anlegen“.
///
/// Ergebnis: Menge der gewählten IDs (Einzelauswahl: 0 oder 1 Element),
/// null = abgebrochen.
Future<Set<int>?> showSearchPicker(
  BuildContext context, {
  required String title,
  required List<PickerEntry> entries,
  required Set<int> selected,
  bool multi = false,
  bool allowNone = true,
  Future<PickerEntry> Function(String name)? onCreate,
}) {
  return showDialog<Set<int>>(
    context: context,
    builder: (_) => _SearchPicker(
      title: title,
      entries: entries,
      selected: selected,
      multi: multi,
      allowNone: allowNone,
      onCreate: onCreate,
    ),
  );
}

class _SearchPicker extends StatefulWidget {
  final String title;
  final List<PickerEntry> entries;
  final Set<int> selected;
  final bool multi;
  final bool allowNone;
  final Future<PickerEntry> Function(String name)? onCreate;

  const _SearchPicker({
    required this.title,
    required this.entries,
    required this.selected,
    required this.multi,
    required this.allowNone,
    required this.onCreate,
  });

  @override
  State<_SearchPicker> createState() => _SearchPickerState();
}

class _SearchPickerState extends State<_SearchPicker> {
  final _search = TextEditingController();
  late final Set<int> _sel = {...widget.selected};
  late List<PickerEntry> _entries = [...widget.entries];
  int _cursor = 0;
  bool _creating = false;
  final _scroll = ScrollController();

  List<PickerEntry> get _filtered {
    final q = _search.text.trim().toLowerCase();
    final list = q.isEmpty
        ? _entries
        : _entries.where((e) => e.name.toLowerCase().contains(q)).toList();
    // Ausgewählte zuerst (bei Mehrfachauswahl), sonst alphabetisch.
    if (widget.multi && q.isEmpty) {
      return [
        ...list.where((e) => _sel.contains(e.id)),
        ...list.where((e) => !_sel.contains(e.id)),
      ];
    }
    return list;
  }

  bool get _canCreate {
    final q = _search.text.trim();
    return widget.onCreate != null &&
        q.isNotEmpty &&
        !_entries.any((e) => e.name.toLowerCase() == q.toLowerCase());
  }

  void _toggle(int id) {
    if (widget.multi) {
      setState(() => _sel.contains(id) ? _sel.remove(id) : _sel.add(id));
    } else {
      Navigator.pop(context, {id});
    }
  }

  Future<void> _create() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final e = await widget.onCreate!(_search.text.trim());
      if (!mounted) return;
      if (!widget.multi) {
        Navigator.pop(context, {e.id});
        return;
      }
      setState(() {
        _entries = [..._entries, e];
        _sel.add(e.id);
        _search.clear();
      });
    } catch (err) {
      if (mounted) showMessage(context, errorText(context.s, err), error: true);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final items = _filtered;
    final total = items.length + (_canCreate ? 1 : 0);
    if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() => _cursor = (_cursor + 1).clamp(0, total - 1));
      _ensureVisible();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() => _cursor = (_cursor - 1).clamp(0, total - 1));
      _ensureVisible();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter) {
      if (isPrimaryModifierPressed() && widget.multi) {
        Navigator.pop(context, _sel);
      } else if (_cursor < items.length) {
        _toggle(items[_cursor].id);
      } else if (_canCreate) {
        _create();
      } else if (widget.multi) {
        Navigator.pop(context, _sel);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _ensureVisible() {
    if (!_scroll.hasClients) return;
    const rowH = 36.0;
    final top = _cursor * rowH;
    final view = _scroll.position.viewportDimension;
    if (top < _scroll.offset) {
      _scroll.jumpTo(top);
    } else if (top + rowH > _scroll.offset + view) {
      _scroll.jumpTo(top + rowH - view);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final items = _filtered;
    return Dialog(
      insetPadding: const EdgeInsets.all(40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380, maxHeight: 520),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(children: [
              Expanded(
                  child: Text(widget.title,
                      style: Theme.of(context).textTheme.titleMedium)),
              if (!widget.multi && widget.allowNone && widget.selected.isNotEmpty)
                TextButton(
                    onPressed: () => Navigator.pop(context, <int>{}),
                    child: Text(s.none)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Focus(
              onKeyEvent: _onKey,
              child: TextField(
                controller: _search,
                autofocus: true,
                onChanged: (_) => setState(() => _cursor = 0),
                decoration: InputDecoration(
                  hintText: s.searchOrCreate,
                  prefixIcon: const Icon(Icons.search, size: 18),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.builder(
              controller: _scroll,
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: items.length + (_canCreate ? 1 : 0),
              itemExtent: 36,
              itemBuilder: (_, i) {
                final highlighted = i == _cursor;
                if (i == items.length) {
                  return _Row(
                    highlighted: highlighted,
                    onTap: _create,
                    leading: _creating
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(Icons.add, size: 18, color: scheme.accentText),
                    label: s.createNamed(_search.text.trim()),
                    labelColor: scheme.accentText,
                  );
                }
                final e = items[i];
                final on = _sel.contains(e.id);
                return _Row(
                  highlighted: highlighted,
                  onTap: () => _toggle(e.id),
                  leading: widget.multi
                      ? Icon(on ? Icons.check_box : Icons.check_box_outline_blank,
                          size: 18, color: on ? scheme.accentText : surfaces.muted)
                      : (on
                          ? Icon(Icons.check, size: 18, color: scheme.accentText)
                          : const SizedBox(width: 18)),
                  dot: e.color,
                  label: e.name,
                  trailing: e.note ?? (e.count != null ? '${e.count}' : null),
                );
              },
            ),
          ),
          if (items.isEmpty && !_canCreate)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(s.noMatches, style: TextStyle(color: surfaces.muted)),
            ),
          if (widget.multi)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Text(s.nSelected(_sel.length),
                    style: TextStyle(color: surfaces.muted, fontSize: 12)),
                const Spacer(),
                TextButton(
                    onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
                const SizedBox(width: 6),
                FilledButton(
                    onPressed: () => Navigator.pop(context, _sel),
                    child: Text(s.apply)),
              ]),
            )
          else
            const SizedBox(height: 10),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final bool highlighted;
  final VoidCallback onTap;
  final Widget leading;
  final Color? dot;
  final String label;
  final Color? labelColor;
  final String? trailing;

  const _Row({
    required this.highlighted,
    required this.onTap,
    required this.leading,
    required this.label,
    this.dot,
    this.labelColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    return Material(
      color: highlighted ? surfaces.selection.withValues(alpha: 0.6) : Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            leading,
            const SizedBox(width: 10),
            if (dot != null) ...[
              Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: labelColor, fontSize: 13)),
            ),
            if (trailing != null)
              Text(trailing!, style: TextStyle(color: surfaces.muted, fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Vorgefertigte Picker für Paperless-Objekte
// ---------------------------------------------------------------------------

/// [inSelection]: wie viele der [total] ausgewählten Dokumente den Tag schon
/// haben (Massenbearbeitung) – diese stehen oben, mit „3 von 5“.
Future<Set<int>?> pickTags(BuildContext context, WidgetRef ref, Set<int> selected,
    {Map<int, int>? inSelection, int total = 0, String? title, bool onlyPresent = false}) {
  final meta = ref.read(metaProvider);
  final s = context.s;
  var tags = [...meta.tagList];
  if (inSelection != null) {
    if (onlyPresent) tags = tags.where((t) => (inSelection[t.id] ?? 0) > 0).toList();
    tags.sort((a, b) => (inSelection[b.id] ?? 0).compareTo(inSelection[a.id] ?? 0));
  }
  return showSearchPicker(
    context,
    title: title ?? s.tags,
    multi: true,
    selected: selected,
    entries: [
      for (final t in tags)
        PickerEntry(t.id, t.name,
            color: t.color,
            count: t.documentCount,
            note: (inSelection?[t.id] ?? 0) > 0 ? s.nOfM(inSelection![t.id]!, total) : null),
    ],
    onCreate: (name) async {
      final t = await ref.read(metadataProvider.notifier).createTag(name);
      return PickerEntry(t.id, t.name, color: t.color);
    },
  );
}

/// Einzelauswahl Korrespondent / Typ / Speicherpfad. Ergebnis: null =
/// abgebrochen, (id: null) = „Keine“.
Future<({int? id})?> pickNamed(
    BuildContext context, WidgetRef ref, NamedKind kind, int? selected,
    {Map<int, int>? inSelection, int total = 0}) async {
  final s = context.s;
  final meta = ref.read(metaProvider);
  final list0 = switch (kind) {
    NamedKind.correspondent => meta.correspondentList,
    NamedKind.documentType => meta.documentTypeList,
    NamedKind.storagePath => meta.storagePathList,
  };
  final list = [...list0];
  if (inSelection != null) {
    list.sort((a, b) => (inSelection[b.id] ?? 0).compareTo(inSelection[a.id] ?? 0));
  }
  final title = switch (kind) {
    NamedKind.correspondent => s.correspondent,
    NamedKind.documentType => s.documentType,
    NamedKind.storagePath => s.storagePath,
  };
  final r = await showSearchPicker(
    context,
    title: title,
    selected: {?selected},
    entries: [
      for (final o in list)
        PickerEntry(o.id, o.name,
            count: o.documentCount,
            note: (inSelection?[o.id] ?? 0) > 0 ? s.nOfM(inSelection![o.id]!, total) : null)
    ],
    // Speicherpfade brauchen ein Pfadmuster – nur in der Weboberfläche
    // anlegen.
    onCreate: kind == NamedKind.storagePath
        ? null
        : (name) async {
            final o = await ref
                .read(metadataProvider.notifier)
                .createNamed(kind, name);
            return PickerEntry(o.id, o.name);
          },
  );
  if (r == null) return null;
  return (id: r.isEmpty ? null : r.first);
}

/// Name zu einer ID (oder null).
String? namedLabel(Metadata meta, NamedKind kind, int? id) {
  if (id == null) return null;
  final NamedObject? o = switch (kind) {
    NamedKind.correspondent => meta.correspondents[id],
    NamedKind.documentType => meta.documentTypes[id],
    NamedKind.storagePath => meta.storagePaths[id],
  };
  return o?.name ?? '#$id';
}
