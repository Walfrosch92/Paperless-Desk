import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'custom_fields_list.dart';

import '../../core/api/models.dart';
import '../../core/api/document_query.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import '../../core/state/session.dart' show clientProvider;
import '../../l10n/strings_more.dart';
import '../documents/filter_bar.dart';
import '../documents/sharing.dart';

/// Verwaltung: Tags, Korrespondenten, Dokumenttypen, Speicherpfade und
/// gespeicherte Ansichten anlegen, bearbeiten und löschen.
class ManagePage extends ConsumerWidget {
  const ManagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    return ColoredBox(
      color: surfaces.list,
      child: DefaultTabController(
        length: 6,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: kTitlebarInset),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 16, 4),
            child: Row(children: [
              Icon(Icons.tune, size: 20, color: Theme.of(context).colorScheme.accentText),
              const SizedBox(width: 10),
              Text(s.manage, style: Theme.of(context).textTheme.titleMedium),
            ]),
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontSize: 13),
            dividerColor: surfaces.hairline,
            tabs: [
              Tab(height: 40, text: s.tags),
              Tab(height: 40, text: s.correspondents),
              Tab(height: 40, text: s.documentTypes),
              Tab(height: 40, text: s.storagePaths),
              Tab(height: 40, text: s.savedViews),
              Tab(height: 40, text: s.customFields),
            ],
          ),
          const Expanded(
            child: TabBarView(children: [
              _ObjectList(ObjectKind.tag),
              _ObjectList(ObjectKind.correspondent),
              _ObjectList(ObjectKind.documentType),
              _ObjectList(ObjectKind.storagePath),
              _ViewList(),
              CustomFieldsList(),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Einheitliche Zeile für Tag/Korrespondent/Typ/Pfad.
class _Obj {
  final int id;
  final String name;
  final int count;
  final MatchRule rule;
  final Color? color;
  final String? path;
  final bool inbox;
  final Tag? tag;
  final NamedObject? named;
  const _Obj(this.id, this.name, this.count, this.rule,
      {this.color, this.path, this.inbox = false, this.tag, this.named});
}

List<_Obj> _objects(Metadata meta, ObjectKind kind) => switch (kind) {
      ObjectKind.tag => [
          for (final t in meta.tagList)
            _Obj(t.id, t.name, t.documentCount, t.rule, color: t.color, inbox: t.isInbox, tag: t)
        ],
      ObjectKind.correspondent => [
          for (final o in meta.correspondentList) _Obj(o.id, o.name, o.documentCount, o.rule, named: o)
        ],
      ObjectKind.documentType => [
          for (final o in meta.documentTypeList) _Obj(o.id, o.name, o.documentCount, o.rule, named: o)
        ],
      ObjectKind.storagePath => [
          for (final o in meta.storagePathList)
            _Obj(o.id, o.name, o.documentCount, o.rule, path: o.path, named: o)
        ],
    };

String matchLabel(S s, MatchAlgorithm a) => switch (a) {
      MatchAlgorithm.none => s.matchNone,
      MatchAlgorithm.any => s.matchAny,
      MatchAlgorithm.all => s.matchAll,
      MatchAlgorithm.literal => s.matchLiteral,
      MatchAlgorithm.regex => s.matchRegex,
      MatchAlgorithm.fuzzy => s.matchFuzzy,
      MatchAlgorithm.auto => s.matchAuto,
    };

FilterKind _filterKind(ObjectKind k) => switch (k) {
      ObjectKind.tag => FilterKind.tag,
      ObjectKind.correspondent => FilterKind.correspondent,
      ObjectKind.documentType => FilterKind.documentType,
      ObjectKind.storagePath => FilterKind.storagePath,
    };

class _ObjectList extends ConsumerStatefulWidget {
  final ObjectKind kind;
  const _ObjectList(this.kind);
  @override
  ConsumerState<_ObjectList> createState() => _ObjectListState();
}

class _ObjectListState extends ConsumerState<_ObjectList> {
  String _q = '';

  /// Mehrfachauswahl für Löschen/Berechtigungen.
  final _sel = <int>{};

  Future<void> _bulkDelete(List<_Obj> all) async {
    final s = context.s;
    final chosen = all.where((o) => _sel.contains(o.id)).toList();
    final docs = chosen.fold<int>(0, (a, o) => a + o.count);
    final ok = await confirm(context,
        title: s.deleteObjectsTitle(chosen.length),
        message: s.deleteObjectsMessage(docs),
        action: s.delete,
        destructive: true);
    if (!ok || !mounted) return;
    try {
      final current = ref.read(sidebarProvider);
      if (chosen.any((o) => current == FilterItem(_filterKind(widget.kind), o.id))) {
        ref.read(sidebarProvider.notifier).select(const AllItem());
      }
      await ref.read(clientProvider).bulkEditObjects(widget.kind.api, _sel.toList(), 'delete');
      ref.invalidate(metadataProvider);
      ref.invalidate(documentListProvider);
      setState(_sel.clear);
      if (mounted) showMessage(context, s.deletedN);
    } catch (e) {
      if (mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  Future<void> _bulkPermissions() async {
    final ids = _sel.toList();
    await showPermissionsDialog(context, ids,
        subtitle: context.s.nItems(ids.length),
        onSave: (p) async {
          await ref.read(clientProvider).bulkEditObjects(widget.kind.api, ids, 'set_permissions',
              permissions: p);
          ref.invalidate(metadataProvider);
        });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final meta = ref.watch(metaProvider);
    final all = _objects(meta, widget.kind);
    final items =
        _q.isEmpty ? all : all.where((o) => o.name.toLowerCase().contains(_q.toLowerCase())).toList();
    final newLabel = switch (widget.kind) {
      ObjectKind.tag => s.newTag,
      ObjectKind.correspondent => s.newCorrespondent,
      ObjectKind.documentType => s.newDocumentType,
      ObjectKind.storagePath => s.newStoragePath,
    };

    // Gelöschte/weggefilterte Einträge nicht ausgewählt lassen.
    _sel.removeWhere((id) => !all.any((o) => o.id == id));
    final allVisibleSelected = items.isNotEmpty && items.every((o) => _sel.contains(o.id));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 24, 10),
        child: _sel.isNotEmpty
            ? SizedBox(
                height: 40,
                child: Row(children: [
                  Checkbox(
                    value: allVisibleSelected ? true : null,
                    tristate: true,
                    onChanged: (_) => setState(() => allVisibleSelected
                        ? _sel.clear()
                        : _sel.addAll(items.map((o) => o.id))),
                  ),
                  const SizedBox(width: 6),
                  Text(s.nSelected(_sel.length),
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  if (!allVisibleSelected)
                    TextButton(
                      onPressed: () => setState(() => _sel.addAll(items.map((o) => o.id))),
                      child: Text(s.selectAll),
                    ),
                  TextButton(onPressed: () => setState(_sel.clear), child: Text(s.clearSelection)),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: _bulkPermissions,
                    icon: const Icon(Icons.lock_outline, size: 17),
                    label: Text(s.permissions),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                      foregroundColor: Theme.of(context).colorScheme.onError,
                    ),
                    onPressed: () => _bulkDelete(all),
                    icon: const Icon(Icons.delete_outline, size: 17),
                    label: Text(s.delete),
                  ),
                ]),
              )
            : Row(children: [
          const SizedBox(width: 10),
          SizedBox(
            width: 280,
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: s.filterList,
                prefixIcon: const Icon(Icons.search, size: 18),
              ),
            ),
          ),
          const Spacer(),
          FilledButton.icon(
            onPressed: () => editObject(context, ref, widget.kind),
            icon: const Icon(Icons.add, size: 18),
            label: Text(newLabel),
          ),
        ]),
      ),
      Divider(height: 1, color: surfaces.hairline),
      Expanded(
        child: items.isEmpty
            ? EmptyState(icon: Icons.inventory_2_outlined, title: _q.isEmpty ? s.nothingYet : s.noMatches)
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, indent: 24, endIndent: 24, color: surfaces.hairline),
                itemBuilder: (_, i) => _row(context, items[i]),
              ),
      ),
    ]);
  }

  Widget _row(BuildContext context, _Obj o) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final sub = [
      if (o.path != null && o.path!.isNotEmpty) o.path!,
      if (o.rule.algorithm != MatchAlgorithm.none)
        o.rule.match.isEmpty || o.rule.algorithm == MatchAlgorithm.auto
            ? matchLabel(s, o.rule.algorithm)
            : '${matchLabel(s, o.rule.algorithm)}: ${o.rule.match}',
    ].join(' · ');
    final selected = _sel.contains(o.id);
    return InkWell(
      // In der Auswahl: Klick wählt an/ab, sonst bearbeiten.
      onTap: _sel.isNotEmpty
          ? () => setState(() => selected ? _sel.remove(o.id) : _sel.add(o.id))
          : () => editObject(context, ref, widget.kind, tag: o.tag, named: o.named),
      child: Container(
        color: selected ? surfaces.selection : null,
        padding: const EdgeInsets.fromLTRB(14, 8, 24, 8),
        child: Row(children: [
          Checkbox(
            value: selected,
            onChanged: (v) => setState(() => v == true ? _sel.add(o.id) : _sel.remove(o.id)),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 26,
            child: o.color != null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: o.color, shape: BoxShape.circle),
                    ),
                  )
                : Icon(
                    switch (widget.kind) {
                      ObjectKind.correspondent => Icons.person_outline,
                      ObjectKind.documentType => Icons.description_outlined,
                      _ => Icons.folder_outlined,
                    },
                    size: 18,
                    color: surfaces.muted),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(o.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                ),
                if (o.inbox) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.inbox_outlined, size: 15, color: scheme.accentText),
                ],
              ]),
              if (sub.isNotEmpty)
                Text(sub,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: surfaces.muted)),
            ]),
          ),
          SizedBox(
            width: 110,
            child: Text(s.nDocuments(o.count),
                textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: surfaces.muted)),
          ),
          const SizedBox(width: 12),
          ToolButton(
            icon: Icons.manage_search,
            tooltip: s.showDocuments,
            onPressed: () => ref
                .read(sidebarProvider.notifier)
                .select(FilterItem(_filterKind(widget.kind), o.id)),
          ),
          ToolButton(
            icon: Icons.edit_outlined,
            tooltip: s.edit.replaceAll(' …', ''),
            onPressed: () => editObject(context, ref, widget.kind, tag: o.tag, named: o.named),
          ),
          ToolButton(
            icon: Icons.delete_outline,
            tooltip: s.delete,
            onPressed: () => deleteObjectFlow(context, ref, widget.kind, o.id, o.name, o.count),
          ),
        ]),
      ),
    );
  }
}

Future<void> deleteObjectFlow(BuildContext context, WidgetRef ref, ObjectKind kind, int id,
    String name, int count) async {
  final s = context.s;
  final ok = await confirm(context,
      title: s.deleteObjectTitle(name),
      message: s.deleteObjectMessage(count),
      action: s.delete,
      destructive: true);
  if (!ok || !context.mounted) return;
  try {
    // Gerade angezeigt? Dann zurück zu „Alle Dokumente“.
    if (ref.read(sidebarProvider) == FilterItem(_filterKind(kind), id)) {
      ref.read(sidebarProvider.notifier).select(const AllItem());
    }
    await ref.read(metadataProvider.notifier).deleteObject(kind, id);
    ref.invalidate(documentListProvider);
  } catch (e) {
    if (context.mounted) showMessage(context, errorText(s, e), error: true);
  }
}

/// Anlegen oder bearbeiten. Ergebnis: ID des Objekts (oder null).
Future<int?> editObject(BuildContext context, WidgetRef ref, ObjectKind kind,
    {Tag? tag, NamedObject? named}) async {
  final r = await showDialog<int>(
    context: context,
    builder: (_) => _ObjectEditor(kind: kind, tag: tag, named: named),
  );
  // -1: im Dialog auf „Löschen“ geklickt.
  if (r == -1 && context.mounted) {
    final id = tag?.id ?? named!.id;
    await deleteObjectFlow(context, ref, kind, id, tag?.name ?? named!.name,
        tag?.documentCount ?? named?.documentCount ?? 0);
    return null;
  }
  return r;
}

class _ObjectEditor extends ConsumerStatefulWidget {
  final ObjectKind kind;
  final Tag? tag;
  final NamedObject? named;
  const _ObjectEditor({required this.kind, this.tag, this.named});

  @override
  ConsumerState<_ObjectEditor> createState() => _ObjectEditorState();
}

const _palette = [
  Color(0xFF4C8C76), Color(0xFF5B7FB5), Color(0xFF3B82F6), Color(0xFF4F9AA8),
  Color(0xFF6B8F4C), Color(0xFFE0B341), Color(0xFFB5735B), Color(0xFFD9534F),
  Color(0xFFB55B7F), Color(0xFF8F6BB0), Color(0xFF7C5CBF), Color(0xFF7A7F8C),
];

class _ObjectEditorState extends ConsumerState<_ObjectEditor> {
  late final _name = TextEditingController(text: widget.tag?.name ?? widget.named?.name ?? '');
  late final _match = TextEditingController(
      text: (widget.tag?.rule ?? widget.named?.rule ?? const MatchRule()).match);
  late final _path = TextEditingController(text: widget.named?.path ?? '');
  late MatchAlgorithm _alg = widget.tag?.rule.algorithm ??
      widget.named?.rule.algorithm ??
      MatchAlgorithm.auto;
  late bool _insensitive = (widget.tag?.rule ?? widget.named?.rule)?.insensitive ?? true;
  late Color _color = widget.tag?.color ?? _palette.first;
  late bool _inbox = widget.tag?.isInbox ?? false;
  bool _busy = false;
  String? _error;

  bool get _isNew => widget.tag == null && widget.named == null;
  int? get _id => widget.tag?.id ?? widget.named?.id;

  @override
  void initState() {
    super.initState();
    if (_isNew && widget.kind == ObjectKind.tag) {
      _color = parseHexColor(MetadataNotifier.suggestColor(DateTime.now().toString()));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _match.dispose();
    _path.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = context.s;
    if (_name.text.trim().isEmpty) {
      setState(() => _error = s.nameRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      ...MatchRule(algorithm: _alg, match: _match.text.trim(), insensitive: _insensitive).toJson(),
      if (widget.kind == ObjectKind.tag) ...{
        'color': colorToHex(_color),
        'is_inbox_tag': _inbox,
      },
      if (widget.kind == ObjectKind.storagePath)
        'path': _path.text.trim().isEmpty ? _name.text.trim() : _path.text.trim(),
    };
    try {
      final id = await ref.read(metadataProvider.notifier).saveObject(widget.kind, _id, data);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(s, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final title = _isNew
        ? switch (widget.kind) {
            ObjectKind.tag => s.newTag,
            ObjectKind.correspondent => s.newCorrespondent,
            ObjectKind.documentType => s.newDocumentType,
            ObjectKind.storagePath => s.newStoragePath,
          }
        : _name.text;
    final usesPattern = _alg != MatchAlgorithm.none && _alg != MatchAlgorithm.auto;

    return AlertDialog(
      title: Row(children: [
        if (widget.kind == ObjectKind.tag) ...[
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(child: Text(title.isEmpty ? '–' : title, overflow: TextOverflow.ellipsis)),
      ]),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: _name,
              autofocus: _isNew,
              decoration: InputDecoration(labelText: s.name),
              onSubmitted: (_) => _save(),
            ),
            if (widget.kind == ObjectKind.tag) ...[
              const SizedBox(height: 16),
              Text(s.color, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in _palette)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c.toARGB32() == _color.toARGB32()
                              ? Theme.of(context).colorScheme.onSurface
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: c.toARGB32() == _color.toARGB32()
                          ? Icon(Icons.check, size: 15, color: onColor(c))
                          : null,
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              SwitchListTile(
                value: _inbox,
                contentPadding: EdgeInsets.zero,
                title: Text(s.inboxTag),
                subtitle: Text(s.inboxTagHint, style: TextStyle(fontSize: 12, color: surfaces.muted)),
                onChanged: (v) => setState(() => _inbox = v),
              ),
            ],
            if (widget.kind == ObjectKind.storagePath) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _path,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: InputDecoration(labelText: s.path, helperText: s.pathHint),
              ),
              const SizedBox(height: 12),
              _PathTester(path: _path),
            ],
            const SizedBox(height: 18),
            DropdownButtonFormField<MatchAlgorithm>(
              initialValue: _alg,
              isExpanded: true,
              decoration: InputDecoration(labelText: s.matching),
              items: [
                for (final a in [
                  MatchAlgorithm.auto,
                  MatchAlgorithm.any,
                  MatchAlgorithm.all,
                  MatchAlgorithm.literal,
                  MatchAlgorithm.regex,
                  MatchAlgorithm.fuzzy,
                  MatchAlgorithm.none,
                ])
                  DropdownMenuItem(value: a, child: Text(matchLabel(s, a))),
              ],
              onChanged: (v) => setState(() => _alg = v ?? _alg),
            ),
            if (usesPattern) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _match,
                decoration: InputDecoration(labelText: s.matchPattern),
              ),
              CheckboxListTile(
                value: _insensitive,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(s.caseInsensitive),
                onChanged: (v) => setState(() => _insensitive = v ?? true),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ]),
        ),
      ),
      actions: [
        if (!_isNew)
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, -1),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: Text(s.delete),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(onPressed: _busy ? null : _save, child: Text(s.save)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Gespeicherte Ansichten
// ---------------------------------------------------------------------------

class _ViewList extends ConsumerWidget {
  const _ViewList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final views = Metadata.sorted(ref.watch(metaProvider).savedViews, (v) => v.name);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
        child: Row(children: [
          Expanded(
            child: Text(s.viewsHint, style: TextStyle(fontSize: 12, color: surfaces.muted)),
          ),
        ]),
      ),
      Divider(height: 1, color: surfaces.hairline),
      Expanded(
        child: views.isEmpty
            ? EmptyState(icon: Icons.bookmark_border, title: s.nothingYet)
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: views.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, indent: 24, endIndent: 24, color: surfaces.hairline),
                itemBuilder: (_, i) {
                  final v = views[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                    child: Row(children: [
                      Icon(Icons.bookmark_border, size: 18, color: surfaces.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(v.name,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                      ),
                      Text(s.showOnDashboard, style: TextStyle(fontSize: 12, color: surfaces.muted)),
                      Switch(
                        value: v.showOnDashboard,
                        onChanged: (on) => _patch(context, ref, v.id, {'show_on_dashboard': on}),
                      ),
                      const SizedBox(width: 12),
                      Text(s.showInSidebar, style: TextStyle(fontSize: 12, color: surfaces.muted)),
                      Switch(
                        value: v.showInSidebar,
                        onChanged: (on) => _patch(context, ref, v.id, {'show_in_sidebar': on}),
                      ),
                      const SizedBox(width: 8),
                      ToolButton(
                        icon: Icons.manage_search,
                        tooltip: s.showDocuments,
                        onPressed: () => ref
                            .read(sidebarProvider.notifier)
                            .select(FilterItem(FilterKind.view, v.id)),
                      ),
                      ToolButton(
                        icon: Icons.edit_outlined,
                        tooltip: s.rename.replaceAll(' …', ''),
                        onPressed: () async {
                          final r = await showViewDialog(context,
                              title: s.rename.replaceAll(' …', ''),
                              name: v.name,
                              sidebar: v.showInSidebar);
                          if (r != null && context.mounted) {
                            _patch(context, ref, v.id,
                                {'name': r.name, 'show_in_sidebar': r.sidebar});
                          }
                        },
                      ),
                      ToolButton(
                        icon: Icons.delete_outline,
                        tooltip: s.delete,
                        onPressed: () => deleteViewFlow(context, ref, v),
                      ),
                    ]),
                  );
                },
              ),
      ),
    ]);
  }

  Future<void> _patch(BuildContext context, WidgetRef ref, int id, Map<String, dynamic> data) async {
    try {
      await ref.read(metadataProvider.notifier).saveView(id, data);
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(context.s, e), error: true);
    }
  }
}

Future<void> deleteViewFlow(BuildContext context, WidgetRef ref, SavedView v) async {
  final s = context.s;
  final ok = await confirm(context,
      title: s.deleteObjectTitle(v.name),
      message: s.deleteForeverMessage,
      action: s.delete,
      destructive: true);
  if (!ok || !context.mounted) return;
  try {
    if (ref.read(sidebarProvider) == FilterItem(FilterKind.view, v.id)) {
      ref.read(sidebarProvider.notifier).select(const AllItem());
    }
    await ref.read(metadataProvider.notifier).deleteView(v.id);
  } catch (e) {
    if (context.mounted) showMessage(context, errorText(s, e), error: true);
  }
}


/// Speicherpfad an einem Beispieldokument ausprobieren (/storage_paths/test/).
class _PathTester extends ConsumerStatefulWidget {
  final TextEditingController path;
  const _PathTester({required this.path});
  @override
  ConsumerState<_PathTester> createState() => _PathTesterState();
}

class _PathTesterState extends ConsumerState<_PathTester> {
  List<Document>? _docs;
  int? _doc;
  bool _busy = false;
  String? _result;
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final page = await ref.read(clientProvider).documents(const DocumentQuery(), pageSize: 25);
      if (!mounted) return;
      setState(() {
        _docs = page.results;
        _doc = page.results.firstOrNull?.id;
      });
    } catch (_) {
      if (mounted) setState(() => _docs = const []);
    }
  }

  Future<void> _test() async {
    if (_doc == null || widget.path.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(clientProvider).testStoragePath(widget.path.text.trim(), _doc!);
      if (!mounted) return;
      setState(() {
        _invalid = r == null || r.isEmpty || r == 'false';
        _result = _invalid ? null : r;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _invalid = true;
          _result = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final docs = _docs;
    if (docs != null && docs.isEmpty) {
      return Text(s.testPathNoDocs, style: TextStyle(fontSize: 12, color: surfaces.muted));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: DropdownButtonFormField<int>(
            initialValue: _doc,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.testPathDocument, isDense: true),
            items: [
              for (final d in docs ?? const <Document>[])
                DropdownMenuItem(value: d.id, child: Text(d.title, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() {
              _doc = v;
              _result = null;
              _invalid = false;
            }),
          ),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: _busy || docs == null ? null : _test,
          icon: _busy
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.play_arrow_outlined, size: 18),
          label: Text(s.testPath),
        ),
      ]),
      if (_result != null || _invalid)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _invalid ? scheme.error.withValues(alpha: 0.1) : surfaces.selection,
            borderRadius: BorderRadius.circular(8),
          ),
          child: _invalid
              ? Text(s.testPathInvalid, style: TextStyle(fontSize: 12.5, color: scheme.error))
              : SelectableText(_result!, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
        ),
    ]);
  }
}
