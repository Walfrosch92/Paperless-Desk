import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/models.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/pickers.dart';
import '../../shared/widgets.dart';
import '../manage/manage_page.dart' show matchLabel;
import 'admin_strings.dart';
import 'permission_matrix.dart';
import 'system_status.dart';
import 'app_config.dart';
import 'processed_mail.dart';
import '../../l10n/strings_more.dart';

typedef Json = Map<String, dynamic>;

/// Rohdaten einer Admin-Liste (workflows, mail_accounts, mail_rules, users, groups).
final adminListProvider = FutureProvider.family<List<Json>, String>(
  (ref, kind) => ref.watch(clientProvider).rawList(kind),
);

Json _copy(Json m) => jsonDecode(jsonEncode(m)) as Json;
int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');
List<int> _ids(dynamic v) =>
    v is List ? v.map(_int).whereType<int>().toList() : <int>[];

/// Administration: Workflows, Mail, Benutzer & Gruppen (nur für Superuser).
class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 5,
      child: ColoredBox(
        color: surfaces.list,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: kTitlebarInset),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 20,
                    color: scheme.accentText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.admin, style: t.titleMedium),
                        Text(s.adminSub, style: t.bodySmall),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse('${ref.read(clientProvider).baseUrl}/'),
                    ),
                    icon: const Icon(Icons.public, size: 17),
                    label: Text(s.openWeb),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.only(left: 12),
                dividerColor: Colors.transparent,
                tabs: [
                  Tab(text: s.workflows),
                  Tab(text: s.mail),
                  Tab(text: s.usersGroups),
                  Tab(text: s.configuration),
                  Tab(text: s.system),
                ],
              ),
            ),
            Divider(height: 1, color: surfaces.hairline),
            const Expanded(
              child: TabBarView(children: [_Workflows(), _Mail(), _Users(), AppConfigView(), SystemStatusView()]),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Gemeinsame Bausteine
// ---------------------------------------------------------------------------

Future<void> _save(
  BuildContext context,
  WidgetRef ref,
  String kind,
  int? id,
  Json data,
) async {
  await ref.read(clientProvider).rawSave(kind, id, data);
  ref.invalidate(adminListProvider(kind));
}

Future<void> _delete(
  BuildContext context,
  WidgetRef ref,
  String kind,
  int id,
  String name,
) async {
  final s = context.s;
  final ok = await confirm(
    context,
    title: s.deleteQuestion(name),
    message: s.cannotUndo,
    action: s.delete,
    destructive: true,
  );
  if (!ok) return;
  try {
    await ref.read(clientProvider).rawDelete(kind, id);
    ref.invalidate(adminListProvider(kind));
  } catch (e) {
    if (context.mounted) showMessage(context, errorText(s, e), error: true);
  }
}

/// Liste mit Überschrift, „Neu“-Knopf und Zeilen.
class _ListSection extends ConsumerWidget {
  final String kind;
  final String title;
  final String newLabel;
  final String empty;
  final VoidCallback onNew;
  final Widget Function(Json item) row;

  const _ListSection({
    required this.kind,
    required this.title,
    required this.newLabel,
    required this.empty,
    required this.onNew,
    required this.row,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final list = ref.watch(adminListProvider(kind));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: SectionLabel(title)),
            FilledButton.tonalIcon(
              onPressed: onNew,
              icon: const Icon(Icons.add, size: 18),
              label: Text(newLabel),
            ),
          ],
        ),
        const SizedBox(height: 8),
        list.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    errorText(s, e),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(adminListProvider(kind)),
                  child: Text(s.retry),
                ),
              ],
            ),
          ),
          data: (items) => items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(empty, style: TextStyle(color: surfaces.muted)),
                )
              : Material(
                  color: surfaces.canvas,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(kRadius),
                    side: BorderSide(color: surfaces.hairline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: surfaces.hairline),
                        row(items[i]),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? sub;
  final bool dim;
  final List<Widget> trailing;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  const _Row({
    required this.icon,
    required this.title,
    this.sub,
    this.dim = false,
    this.trailing = const [],
    required this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: dim
                  ? surfaces.muted
                  : Theme.of(context).colorScheme.accentText,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Opacity(
                opacity: dim ? 0.6 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (sub != null && sub!.isNotEmpty)
                      Text(
                        sub!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: surfaces.muted),
                      ),
                  ],
                ),
              ),
            ),
            ...trailing,
            ToolButton(
              icon: Icons.edit_outlined,
              tooltip: s.edit,
              onPressed: onEdit,
            ),
            if (onDelete != null)
              ToolButton(
                icon: Icons.delete_outline,
                tooltip: s.delete,
                onPressed: onDelete,
              ),
          ],
        ),
      ),
    );
  }
}

/// Großer Bearbeiten-Dialog mit Speichern/Fehleranzeige.
class _EditorDialog extends StatefulWidget {
  final String title;
  final double width;
  final List<Widget> Function(void Function(VoidCallback) setState) body;
  final Future<void> Function() onSave;
  final bool Function()? canSave;
  final List<Widget> extraActions;

  const _EditorDialog({
    required this.title,
    required this.body,
    required this.onSave,
    this.canSave,
    this.width = 620,
    this.extraActions = const [],
  });

  @override
  State<_EditorDialog> createState() => _EditorDialogState();
}

class _EditorDialogState extends State<_EditorDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: widget.width,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              ...widget.body(setState),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        ...widget.extraActions,
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: _busy || !(widget.canSave?.call() ?? true) ? null : _save,
          child: Text(s.save),
        ),
      ],
    );
  }
}

/// Textfeld, das direkt in eine Map schreibt.
class _Text extends StatefulWidget {
  final Json map;
  final String field;
  final String label;
  final String? helper;
  final bool number;
  final bool obscure;
  final int lines;
  final VoidCallback? onChanged;
  const _Text(
    this.map,
    this.field,
    this.label, {
    this.helper,
    this.number = false,
    this.obscure = false,
    this.lines = 1,
    this.onChanged,
  });

  @override
  State<_Text> createState() => _TextState();
}

class _TextState extends State<_Text> {
  late final _c = TextEditingController(
    text: '${widget.map[widget.field] ?? ''}',
  );
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: _c,
      obscureText: widget.obscure,
      minLines: widget.lines > 1 ? widget.lines : null,
      maxLines: widget.lines > 1 ? widget.lines + 4 : 1,
      keyboardType: widget.number ? TextInputType.number : null,
      inputFormatters: widget.number
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helper,
        isDense: true,
      ),
      onChanged: (v) {
        widget.map[widget.field] = widget.number ? (int.tryParse(v)) : v;
        widget.onChanged?.call();
      },
    ),
  );
}

/// Auswahlfeld (int-Werte) direkt auf eine Map.
Widget _choice<T>(
  BuildContext context,
  Json map,
  String field,
  String label,
  List<(T, String)> options,
  void Function(VoidCallback) setState,
) {
  final cur = map[field];
  final value = options.any((o) => o.$1 == cur) ? cur as T : null;
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: DropdownButtonFormField<T>(
      initialValue: value,
      isDense: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        for (final (v, l) in options)
          DropdownMenuItem(value: v, child: Text(l)),
      ],
      onChanged: (v) => setState(() => map[field] = v),
    ),
  );
}

Widget _switch(
  String label,
  Json map,
  String field,
  void Function(VoidCallback) setState, {
  bool def = false,
}) => Material(
  // Eigene Material-Ebene: die Karten darunter haben eine Hintergrundfarbe.
  type: MaterialType.transparency,
  child: SwitchListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: const TextStyle(fontSize: 13)),
    value: map[field] as bool? ?? def,
    onChanged: (v) => setState(() => map[field] = v),
  ),
);

/// Zeile „Label: Wert  [Auswählen …]“ für Tags und Stammdaten.
class _PickField extends ConsumerWidget {
  final String label;
  final String value;
  final Future<void> Function() onPick;
  final VoidCallback? onClear;
  const _PickField({
    required this.label,
    required this.value,
    required this.onPick,
    this.onClear,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: surfaces.muted),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? s.none : value,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          if (onClear != null && value.isNotEmpty)
            ToolButton(
              icon: Icons.close,
              tooltip: s.delete,
              onPressed: onClear,
            ),
          TextButton(onPressed: onPick, child: Text(s.choose)),
        ],
      ),
    );
  }
}

String _tagNames(Metadata meta, List<int> ids) =>
    ids.map((i) => meta.tags[i]?.name ?? '#$i').join(', ');

// ---------------------------------------------------------------------------
// Workflows
// ---------------------------------------------------------------------------

class _Workflows extends ConsumerWidget {
  const _Workflows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        _ListSection(
          kind: 'workflows',
          title: s.workflows,
          newLabel: s.newWorkflow,
          empty: s.noWorkflows,
          onNew: () => _editWorkflow(context, ref, null),
          row: (w) {
            final trig = (w['triggers'] as List? ?? const [])
                .whereType<Map>()
                .map((t) => _trigLabel(s, _int(t['type'])));
            final act = (w['actions'] as List? ?? const [])
                .whereType<Map>()
                .map((a) => _actLabel(s, _int(a['type'])));
            return _Row(
              icon: Icons.account_tree_outlined,
              title: '${w['name'] ?? ''}',
              sub:
                  '${s.triggers}: ${trig.join(', ')} · ${s.actions}: ${act.join(', ')}',
              dim: w['enabled'] == false,
              trailing: [
                Switch(
                  value: w['enabled'] != false,
                  onChanged: (v) =>
                      _save(context, ref, 'workflows', _int(w['id']), {
                        'enabled': v,
                      }).catchError((Object e) {
                        if (context.mounted)
                          showMessage(context, errorText(s, e), error: true);
                      }),
                ),
              ],
              onEdit: () => _editWorkflow(context, ref, w),
              onDelete: () => _delete(
                context,
                ref,
                'workflows',
                _int(w['id'])!,
                '${w['name']}',
              ),
            );
          },
        ),
      ],
    );
  }
}

String _trigLabel(S s, int? t) => switch (t) {
  1 => s.trigConsumption,
  2 => s.trigAdded,
  3 => s.trigUpdated,
  4 => s.trigScheduled,
  _ => '?',
};

String _actLabel(S s, int? t) => switch (t) {
  1 => s.actAssign,
  2 => s.actRemove,
  3 => s.actEmail,
  4 => s.actWebhook,
  _ => s.actOther,
};

Future<void> _editWorkflow(
  BuildContext context,
  WidgetRef ref,
  Json? existing,
) async {
  final s = context.s;
  final w = existing == null
      ? <String, dynamic>{
          'name': '',
          'order': 0,
          'enabled': true,
          'triggers': [
            {
              'type': 2,
              'sources': [1, 2, 3, 4],
              'matching_algorithm': 0,
              'match': '',
              'is_insensitive': true,
            },
          ],
          'actions': [
            {'type': 1},
          ],
        }
      : _copy(existing);
  final triggers = (w['triggers'] as List).cast<Json>();
  final actions = (w['actions'] as List).cast<Json>();

  await showDialog<bool>(
    context: context,
    builder: (_) => _EditorDialog(
      title: existing == null ? s.newWorkflow : s.editWorkflow,
      width: 720,
      canSave: () => '${w['name']}'.trim().isNotEmpty,
      onSave: () => _save(context, ref, 'workflows', _int(w['id']), {
        'name': '${w['name']}'.trim(),
        'order': _int(w['order']) ?? 0,
        'enabled': w['enabled'] != false,
        'triggers': triggers,
        'actions': actions,
      }),
      body: (setState) => [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _Text(w, 'name', s.name, onChanged: () => setState(() {})),
            ),
            const SizedBox(width: 12),
            Expanded(child: _Text(w, 'order', s.order, number: true)),
            const SizedBox(width: 12),
            SizedBox(
              width: 140,
              child: _switch(s.enabled, w, 'enabled', setState, def: true),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SectionLabel(s.triggers),
        for (final t in triggers)
          _Box(
            key: ObjectKey(t),
            onRemove: triggers.length > 1
                ? () => setState(() => triggers.remove(t))
                : null,
            child: _TriggerEditor(t, setState),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(
              () => triggers.add({
                'type': 2,
                'sources': [1, 2, 3, 4],
                'matching_algorithm': 0,
                'match': '',
                'is_insensitive': true,
              }),
            ),
            icon: const Icon(Icons.add, size: 17),
            label: Text(s.addTrigger),
          ),
        ),
        const SizedBox(height: 6),
        SectionLabel(s.actions),
        for (final a in actions)
          _Box(
            key: ObjectKey(a),
            onRemove: actions.length > 1
                ? () => setState(() => actions.remove(a))
                : null,
            child: _ActionEditor(a, setState),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PopupMenuButton<int>(
            onSelected: (t) => setState(() => actions.add({
                  'type': t,
                  if (t == 3)
                    'email': {'subject': '', 'body': '', 'to': '', 'include_document': false},
                  if (t == 4)
                    'webhook': {
                      'url': '',
                      'use_params': true,
                      'as_json': false,
                      'params': <String, dynamic>{},
                      'body': '',
                      'headers': <String, dynamic>{},
                      'include_document': false,
                    },
                })),
            itemBuilder: (_) => [
              PopupMenuItem(value: 1, child: Text(s.actAssign)),
              PopupMenuItem(value: 2, child: Text(s.actRemove)),
              PopupMenuItem(value: 3, child: Text(s.actEmail)),
              PopupMenuItem(value: 4, child: Text(s.actWebhook)),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add,
                    size: 17,
                    color: Theme.of(context).colorScheme.accentText,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    s.addAction,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.accentText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Box extends StatelessWidget {
  final Widget child;
  final VoidCallback? onRemove;
  const _Box({super.key, required this.child, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 6),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
      decoration: BoxDecoration(
        color: surfaces.canvas,
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: child),
          if (onRemove != null)
            ToolButton(
              icon: Icons.close,
              tooltip: context.s.delete,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _TriggerEditor extends ConsumerWidget {
  final Json t;
  final void Function(VoidCallback) setState;
  const _TriggerEditor(this.t, this.setState);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final meta = ref.watch(metaProvider);
    final type = _int(t['type']) ?? 2;
    final sources = _ids(t['sources']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choice<int>(context, t, 'type', s.triggers, [
          (1, s.trigConsumption),
          (2, s.trigAdded),
          (3, s.trigUpdated),
          (4, s.trigScheduled),
        ], setState),
        if (type == 1 || type == 2) ...[
          Text(s.sources, style: const TextStyle(fontSize: 12.5)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (final (v, l) in [
                (1, s.srcFolder),
                (2, s.srcApi),
                (3, s.srcMail),
                (4, s.srcWeb),
              ])
                FilterChip(
                  label: Text(l),
                  selected: sources.contains(v),
                  visualDensity: VisualDensity.compact,
                  onSelected: (on) => setState(
                    () => t['sources'] = on
                        ? [...sources, v]
                        : (sources..remove(v)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (type != 4) ...[
          Row(
            children: [
              Expanded(child: _Text(t, 'filter_filename', s.filterFilename)),
              if (type == 1) ...[
                const SizedBox(width: 12),
                Expanded(child: _Text(t, 'filter_path', s.filterPath)),
              ],
            ],
          ),
        ],
        if (type != 1) ...[
          _PickField(
            label: s.filterHasTags,
            value: _tagNames(meta, _ids(t['filter_has_tags'])),
            onPick: () async {
              final r = await pickTags(
                context,
                ref,
                _ids(t['filter_has_tags']).toSet(),
              );
              if (r != null) setState(() => t['filter_has_tags'] = r.toList());
            },
            onClear: () => setState(() => t['filter_has_tags'] = <int>[]),
          ),
          Row(
            children: [
              Expanded(
                child: _choice<int>(
                  context,
                  t,
                  'matching_algorithm',
                  s.contentMatch,
                  [
                    for (final m in MatchAlgorithm.values.where(
                      (m) => m != MatchAlgorithm.auto,
                    ))
                      (m.id, matchLabel(s, m)),
                  ],
                  setState,
                ),
              ),
              const SizedBox(width: 12),
              if ((_int(t['matching_algorithm']) ?? 0) != 0)
                Expanded(child: _Text(t, 'match', s.matchPattern)),
            ],
          ),
        ],
        if (type == 4) ...[
          Row(
            children: [
              Expanded(
                child: _Text(
                  t,
                  'schedule_offset_days',
                  s.offsetDays,
                  number: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _choice<String>(
                  context,
                  t,
                  'schedule_date_field',
                  s.dateField,
                  [
                    ('added', s.sortAdded),
                    ('created', s.sortCreated),
                    ('modified', s.sortModified),
                  ],
                  setState,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _switch(
                  s.recurring,
                  t,
                  'schedule_is_recurring',
                  setState,
                ),
              ),
              const SizedBox(width: 12),
              if (t['schedule_is_recurring'] == true)
                Expanded(
                  child: _Text(
                    t,
                    'schedule_recurring_interval_days',
                    s.intervalDays,
                    number: true,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ActionEditor extends ConsumerWidget {
  final Json a;
  final void Function(VoidCallback) setState;
  const _ActionEditor(this.a, this.setState);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final meta = ref.watch(metaProvider);
    final type = _int(a['type']) ?? 1;
    final surfaces = Surfaces.of(context);

    Widget named(String label, String field, NamedKind kind) => _PickField(
      label: label,
      value: namedLabel(meta, kind, _int(a[field])) ?? '',
      onPick: () async {
        final r = await pickNamed(context, ref, kind, _int(a[field]));
        if (r != null) setState(() => a[field] = r.id);
      },
      onClear: () => setState(() => a[field] = null),
    );

    if (type == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.actAssign,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          _Text(a, 'assign_title', s.assignTitle),
          _PickField(
            label: s.tags,
            value: _tagNames(meta, _ids(a['assign_tags'])),
            onPick: () async {
              final r = await pickTags(
                context,
                ref,
                _ids(a['assign_tags']).toSet(),
              );
              if (r != null) setState(() => a['assign_tags'] = r.toList());
            },
            onClear: () => setState(() => a['assign_tags'] = <int>[]),
          ),
          named(
            s.correspondent,
            'assign_correspondent',
            NamedKind.correspondent,
          ),
          named(s.documentType, 'assign_document_type', NamedKind.documentType),
          named(s.storagePath, 'assign_storage_path', NamedKind.storagePath),
        ],
      );
    }
    if (type == 2) {
      final all = a['remove_all_tags'] == true;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.actRemove,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          _switch(s.removeAllTags, a, 'remove_all_tags', setState),
          if (!all)
            _PickField(
              label: s.removeTheseTags,
              value: _tagNames(meta, _ids(a['remove_tags'])),
              onPick: () async {
                final r = await pickTags(
                  context,
                  ref,
                  _ids(a['remove_tags']).toSet(),
                );
                if (r != null) setState(() => a['remove_tags'] = r.toList());
              },
              onClear: () => setState(() => a['remove_tags'] = <int>[]),
            ),
          _switch(
            s.removeCorrespondent,
            a,
            'remove_all_correspondents',
            setState,
          ),
          _switch(s.removeDocType, a, 'remove_all_document_types', setState),
          _switch(s.removeStoragePath, a, 'remove_all_storage_paths', setState),
          _switch(s.removeOwner, a, 'remove_all_owners', setState),
          _switch(s.removePermissions, a, 'remove_all_permissions', setState),
        ],
      );
    }
    if (type == 3) {
      if (a['email'] is! Map) a['email'] = <String, dynamic>{};
      final e = a['email'] as Json;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.actEmail, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          _Text(e, 'subject', s.emailSubject),
          _Text(e, 'body', s.emailBody, lines: 4),
          _Text(e, 'to', s.emailTo),
          _switch(s.includeDocument, e, 'include_document', setState),
          Text(s.placeholdersHint, style: TextStyle(fontSize: 11.5, color: surfaces.muted)),
        ],
      );
    }
    if (type == 4) {
      if (a['webhook'] is! Map) a['webhook'] = <String, dynamic>{};
      final w = a['webhook'] as Json;
      final useParams = w['use_params'] != false;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.actWebhook, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          _Text(w, 'url', s.webhookUrl),
          _switch(s.webhookUseParams, w, 'use_params', setState, def: true),
          _switch(s.webhookAsJson, w, 'as_json', setState),
          if (useParams)
            _KvText(w, 'params', s.webhookParams, '=')
          else
            _Text(w, 'body', s.webhookBody, lines: 4),
          _KvText(w, 'headers', s.webhookHeaders, ':'),
          _switch(s.includeDocument, w, 'include_document', setState),
          Text(s.placeholdersHint, style: TextStyle(fontSize: 11.5, color: surfaces.muted)),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

/// Schlüssel/Wert-Paare (Map) als Textzeilen „Name=Wert“ bzw. „Name: Wert“.
class _KvText extends StatefulWidget {
  final Json map;
  final String field;
  final String label;
  final String sep;
  const _KvText(this.map, this.field, this.label, this.sep);

  @override
  State<_KvText> createState() => _KvTextState();
}

class _KvTextState extends State<_KvText> {
  late final _c = TextEditingController(
    text: [
      if (widget.map[widget.field] is Map)
        for (final e in (widget.map[widget.field] as Map).entries)
          '${e.key}${widget.sep == ':' ? ': ' : '='}${e.value}',
    ].join('\n'),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: _c,
          minLines: 2,
          maxLines: 6,
          style: const TextStyle(fontFamily: 'Menlo', fontSize: 12.5),
          decoration: InputDecoration(labelText: widget.label, isDense: true),
          onChanged: (v) {
            final out = <String, dynamic>{};
            for (final line in v.split('\n')) {
              final i = line.indexOf(widget.sep);
              if (i <= 0) continue;
              out[line.substring(0, i).trim()] = line.substring(i + 1).trim();
            }
            widget.map[widget.field] = out;
          },
        ),
      );
}

// ---------------------------------------------------------------------------
// Mail
// ---------------------------------------------------------------------------

class _Mail extends ConsumerWidget {
  const _Mail();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final accounts =
        ref.watch(adminListProvider('mail_accounts')).value ?? const <Json>[];
    String accountName(int? id) =>
        '${accounts.where((a) => _int(a['id']) == id).firstOrNull?['name'] ?? ''}';

    final oauth = ref.watch(clientProvider).oauthUrls;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        if (oauth.isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (oauth['gmail_oauth_url'] != null)
              OutlinedButton.icon(
                onPressed: () => launchUrl(Uri.parse(oauth['gmail_oauth_url']!)),
                icon: const Icon(Icons.mail_outline, size: 17),
                label: Text(s.connectGmail),
              ),
            if (oauth['outlook_oauth_url'] != null)
              OutlinedButton.icon(
                onPressed: () => launchUrl(Uri.parse(oauth['outlook_oauth_url']!)),
                icon: const Icon(Icons.mail_outline, size: 17),
                label: Text(s.connectOutlook),
              ),
            TextButton.icon(
              onPressed: () => ref.invalidate(adminListProvider('mail_accounts')),
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(s.reload),
            ),
          ]),
          const SizedBox(height: 4),
          Text(s.oauthHint, style: TextStyle(fontSize: 11.5, color: Surfaces.of(context).muted)),
          const SizedBox(height: 16),
        ],
        _ListSection(
          kind: 'mail_accounts',
          title: s.mailAccounts,
          newLabel: s.newAccount,
          empty: s.noAccounts,
          onNew: () => _editAccount(context, ref, null),
          row: (a) => _Row(
            icon: Icons.alternate_email,
            title: '${a['name'] ?? ''}',
            sub: [
              a['username'],
              a['imap_server'],
            ].where((e) => e != null && '$e'.isNotEmpty).join(' · '),
            trailing: [
              TextButton(
                onPressed: () async {
                  try {
                    await ref
                        .read(clientProvider)
                        .processMailAccount(_int(a['id'])!);
                    if (context.mounted) showMessage(context, s.processStarted);
                  } catch (e) {
                    if (context.mounted)
                      showMessage(context, errorText(s, e), error: true);
                  }
                },
                child: Text(s.processNow),
              ),
            ],
            onEdit: () => _editAccount(context, ref, a),
            onDelete: () => _delete(
              context,
              ref,
              'mail_accounts',
              _int(a['id'])!,
              '${a['name']}',
            ),
          ),
        ),
        const SizedBox(height: 24),
        _ListSection(
          kind: 'mail_rules',
          title: s.mailRules,
          newLabel: s.newRule,
          empty: s.noRules,
          onNew: () => _editRule(context, ref, null, accounts),
          row: (r) => _Row(
            icon: Icons.rule,
            title: '${r['name'] ?? ''}',
            sub: [
              accountName(_int(r['account'])),
              '${r['folder'] ?? ''}',
              if ('${r['filter_from'] ?? ''}'.isNotEmpty)
                '${s.filterFrom}: ${r['filter_from']}',
            ].where((e) => e.isNotEmpty).join(' · '),
            dim: r['enabled'] == false,
            trailing: [
              ToolButton(
                icon: Icons.history,
                tooltip: s.processedMail,
                onPressed: () => showProcessedMail(context, _int(r['id'])!, '${r['name'] ?? ''}'),
              ),
              Switch(
                value: r['enabled'] != false,
                onChanged: (v) =>
                    _save(context, ref, 'mail_rules', _int(r['id']), {
                      'enabled': v,
                    }).catchError((Object e) {
                      if (context.mounted)
                        showMessage(context, errorText(s, e), error: true);
                    }),
              ),
            ],
            onEdit: () => _editRule(context, ref, r, accounts),
            onDelete: () => _delete(
              context,
              ref,
              'mail_rules',
              _int(r['id'])!,
              '${r['name']}',
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _editAccount(
  BuildContext context,
  WidgetRef ref,
  Json? existing,
) async {
  final s = context.s;
  final a = existing == null
      ? <String, dynamic>{
          'name': '',
          'imap_server': '',
          'imap_port': 993,
          'imap_security': 2,
          'username': '',
          'password': '',
          'character_set': 'UTF-8',
          'account_type': 1,
        }
      : _copy(existing);
  final oauth = (_int(a['account_type']) ?? 1) != 1;
  // Paperless liefert das Passwort maskiert – nur senden, wenn geändert.
  final pw = <String, dynamic>{'password': ''};

  Json payload() => {
    for (final k in [
      'name',
      'imap_server',
      'imap_port',
      'imap_security',
      'username',
      'character_set',
      'account_type',
    ])
      k: a[k],
    if ('${pw['password']}'.isNotEmpty) 'password': pw['password'],
  };

  await showDialog<bool>(
    context: context,
    builder: (dctx) => _EditorDialog(
      title: existing == null ? s.newAccount : '${a['name']}',
      canSave: () =>
          '${a['name']}'.trim().isNotEmpty &&
          '${a['imap_server']}'.trim().isNotEmpty,
      onSave: () =>
          _save(context, ref, 'mail_accounts', _int(a['id']), payload()),
      extraActions: [
        TextButton.icon(
          icon: const Icon(Icons.network_check, size: 17),
          label: Text(s.testConnection),
          onPressed: () async {
            try {
              await ref.read(clientProvider).testMailAccount({
                ...payload(),
                if (a['id'] != null) 'id': a['id'],
              });
              if (dctx.mounted) showMessage(dctx, s.connectionOk);
            } catch (e) {
              if (dctx.mounted) showMessage(dctx, errorText(s, e), error: true);
            }
          },
        ),
      ],
      body: (setState) => [
        if (oauth)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              s.oauthAccount,
              style: TextStyle(fontSize: 12, color: Surfaces.of(context).muted),
            ),
          ),
        _Text(a, 'name', s.name, onChanged: () => setState(() {})),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _Text(
                a,
                'imap_server',
                s.imapServer,
                onChanged: () => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _Text(a, 'imap_port', s.port, number: true)),
          ],
        ),
        _choice<int>(context, a, 'imap_security', s.security, [
          (1, s.secNone),
          (2, 'SSL/TLS'),
          (3, 'STARTTLS'),
        ], setState),
        _Text(a, 'username', s.username),
        if (!oauth)
          _Text(
            pw,
            'password',
            s.password,
            obscure: true,
            helper: existing == null ? null : s.passwordKeep,
          ),
        _Text(a, 'character_set', s.charset),
      ],
    ),
  );
}

Future<void> _editRule(
  BuildContext context,
  WidgetRef ref,
  Json? existing,
  List<Json> accounts,
) async {
  final s = context.s;
  final r = existing == null
      ? <String, dynamic>{
          'name': '',
          'account': accounts.isEmpty ? null : _int(accounts.first['id']),
          'enabled': true,
          'folder': 'INBOX',
          'maximum_age': 30,
          'attachment_type': 1,
          'consumption_scope': 1,
          'action': 3,
          'action_parameter': '',
          'assign_title_from': 1,
          'assign_correspondent_from': 1,
          'assign_tags': <int>[],
          'order': 0,
        }
      : _copy(existing);

  await showDialog<bool>(
    context: context,
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final meta = ref.watch(metaProvider);
        return _EditorDialog(
          title: existing == null ? s.newRule : '${r['name']}',
          width: 680,
          canSave: () =>
              '${r['name']}'.trim().isNotEmpty && r['account'] != null,
          onSave: () =>
              _save(context, ref, 'mail_rules', _int(r['id']), r..remove('id')),
          body: (setState) {
            final action = _int(r['action']) ?? 3;
            return [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _Text(
                      r,
                      'name',
                      s.name,
                      onChanged: () => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _Text(r, 'order', s.order, number: true)),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 120,
                    child: _switch(
                      s.enabled,
                      r,
                      'enabled',
                      setState,
                      def: true,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: _choice<int>(context, r, 'account', s.account, [
                      for (final a in accounts)
                        (_int(a['id'])!, '${a['name']}'),
                    ], setState),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _Text(r, 'folder', s.folder)),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _Text(r, 'filter_from', s.filterFrom)),
                  const SizedBox(width: 12),
                  Expanded(child: _Text(r, 'filter_to', s.filterTo)),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _Text(r, 'filter_subject', s.filterSubject)),
                  const SizedBox(width: 12),
                  Expanded(child: _Text(r, 'filter_body', s.filterBody)),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: _Text(r, 'maximum_age', s.maxAge, number: true),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _choice<int>(
                      context,
                      r,
                      'attachment_type',
                      s.attachmentType,
                      [(1, s.attOnlyAttachments), (2, s.attEverything)],
                      setState,
                    ),
                  ),
                ],
              ),
              _choice<int>(context, r, 'consumption_scope', s.scope, [
                (1, s.scopeAttachments),
                (2, s.scopeEml),
                (3, s.scopeEverything),
              ], setState),
              Row(
                children: [
                  Expanded(
                    child: _choice<int>(context, r, 'action', s.afterwards, [
                      (1, s.mailDelete),
                      (2, s.mailMove),
                      (3, s.mailRead),
                      (4, s.mailFlag),
                      (5, s.mailTag),
                    ], setState),
                  ),
                  const SizedBox(width: 12),
                  if (action == 2 || action == 5)
                    Expanded(
                      child: _Text(r, 'action_parameter', s.actionParameter),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: _choice<int>(
                      context,
                      r,
                      'assign_title_from',
                      s.titleFrom,
                      [
                        (1, s.titleSubject),
                        (2, s.titleFilename),
                        (3, s.titleNone),
                      ],
                      setState,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _choice<int>(
                      context,
                      r,
                      'assign_correspondent_from',
                      s.correspondentFrom,
                      [
                        (1, s.corrNothing),
                        (2, s.corrEmail),
                        (3, s.corrName),
                        (4, s.corrCustom),
                      ],
                      setState,
                    ),
                  ),
                ],
              ),
              if (_int(r['assign_correspondent_from']) == 4)
                _PickField(
                  label: s.correspondent,
                  value:
                      namedLabel(
                        meta,
                        NamedKind.correspondent,
                        _int(r['assign_correspondent']),
                      ) ??
                      '',
                  onPick: () async {
                    final x = await pickNamed(
                      context,
                      ref,
                      NamedKind.correspondent,
                      _int(r['assign_correspondent']),
                    );
                    if (x != null)
                      setState(() => r['assign_correspondent'] = x.id);
                  },
                ),
              _PickField(
                label: s.tags,
                value: _tagNames(meta, _ids(r['assign_tags'])),
                onPick: () async {
                  final x = await pickTags(
                    context,
                    ref,
                    _ids(r['assign_tags']).toSet(),
                  );
                  if (x != null) setState(() => r['assign_tags'] = x.toList());
                },
                onClear: () => setState(() => r['assign_tags'] = <int>[]),
              ),
              _PickField(
                label: s.documentType,
                value:
                    namedLabel(
                      meta,
                      NamedKind.documentType,
                      _int(r['assign_document_type']),
                    ) ??
                    '',
                onPick: () async {
                  final x = await pickNamed(
                    context,
                    ref,
                    NamedKind.documentType,
                    _int(r['assign_document_type']),
                  );
                  if (x != null)
                    setState(() => r['assign_document_type'] = x.id);
                },
                onClear: () => setState(() => r['assign_document_type'] = null),
              ),
              _switch(
                s.ownerFromRule,
                r,
                'assign_owner_from_rule',
                setState,
                def: true,
              ),
            ];
          },
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Benutzer & Gruppen
// ---------------------------------------------------------------------------

class _Users extends ConsumerWidget {
  const _Users();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final me = ref.watch(clientProvider).info.userId;
    final groups =
        ref.watch(adminListProvider('groups')).value ?? const <Json>[];
    final users = ref.watch(adminListProvider('users')).value ?? const <Json>[];
    String groupNames(List<int> ids) => ids
        .map(
          (i) =>
              '${groups.where((g) => _int(g['id']) == i).firstOrNull?['name'] ?? '#$i'}',
        )
        .join(', ');

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        _ListSection(
          kind: 'users',
          title: s.users,
          newLabel: s.newUser,
          empty: '–',
          onNew: () => _editUser(context, ref, null, groups),
          row: (u) {
            final name = [
              u['first_name'],
              u['last_name'],
            ].where((e) => e != null && '$e'.isNotEmpty).join(' ');
            final self = _int(u['id']) == me;
            return _Row(
              icon: u['is_superuser'] == true
                  ? Icons.shield_outlined
                  : Icons.person_outline,
              title: name.isEmpty
                  ? '${u['username']}'
                  : '$name (${u['username']})',
              sub: [
                if (self) s.you,
                if (u['is_superuser'] == true) s.admin,
                if (u['is_active'] == false) s.inactive,
                if ('${u['email'] ?? ''}'.isNotEmpty) '${u['email']}',
                groupNames(_ids(u['groups'])),
              ].where((e) => e.isNotEmpty).join(' · '),
              dim: u['is_active'] == false,
              onEdit: () => _editUser(context, ref, u, groups),
              onDelete: self
                  ? null
                  : () => _delete(
                      context,
                      ref,
                      'users',
                      _int(u['id'])!,
                      '${u['username']}',
                    ),
            );
          },
        ),
        const SizedBox(height: 24),
        _ListSection(
          kind: 'groups',
          title: s.groups,
          newLabel: s.newGroup,
          empty: '–',
          onNew: () => _editGroup(context, ref, null),
          row: (g) {
            final n = users
                .where((u) => _ids(u['groups']).contains(_int(g['id'])))
                .length;
            return _Row(
              icon: Icons.group_outlined,
              title: '${g['name'] ?? ''}',
              sub: s.nUsers(n),
              onEdit: () => _editGroup(context, ref, g),
              onDelete: () => _delete(
                context,
                ref,
                'groups',
                _int(g['id'])!,
                '${g['name']}',
              ),
            );
          },
        ),
      ],
    );
  }
}

Future<void> _editUser(
  BuildContext context,
  WidgetRef ref,
  Json? existing,
  List<Json> groups,
) async {
  final s = context.s;
  final u = existing == null
      ? <String, dynamic>{
          'username': '',
          'first_name': '',
          'last_name': '',
          'email': '',
          'is_active': true,
          'is_superuser': false,
          'is_staff': false,
          'groups': <int>[],
          'user_permissions': <String>[],
        }
      : _copy(existing);
  u['user_permissions'] = _perms(u['user_permissions']).toList();
  // Rechte aus Gruppen: „documents.view_document“ → „view_document“.
  final inherited = _perms(u['inherited_permissions']);
  final pw = <String, dynamic>{'password': ''};

  await showDialog<bool>(
    context: context,
    builder: (_) => _EditorDialog(
      title: existing == null ? s.newUser : '${u['username']}',
      canSave: () =>
          '${u['username']}'.trim().isNotEmpty &&
          (existing != null || '${pw['password']}'.isNotEmpty),
      onSave: () => _save(context, ref, 'users', _int(u['id']), {
        for (final k in [
          'username',
          'first_name',
          'last_name',
          'email',
          'is_active',
          'is_superuser',
          'is_staff',
          'groups',
          'user_permissions',
        ])
          k: u[k],
        if ('${pw['password']}'.isNotEmpty) 'password': pw['password'],
      }),
      body: (setState) {
        final sel = _ids(u['groups']);
        return [
          _Text(u, 'username', s.username, onChanged: () => setState(() {})),
          Row(
            children: [
              Expanded(child: _Text(u, 'first_name', s.firstName)),
              const SizedBox(width: 12),
              Expanded(child: _Text(u, 'last_name', s.lastName)),
            ],
          ),
          _Text(u, 'email', s.email),
          _Text(
            pw,
            'password',
            s.password,
            obscure: true,
            helper: existing == null ? null : s.passwordKeep,
            onChanged: () => setState(() {}),
          ),
          _switch(s.active, u, 'is_active', setState, def: true),
          _switch(s.superuser, u, 'is_superuser', setState),
          _switch(s.staff, u, 'is_staff', setState),
          const SizedBox(height: 6),
          Text(s.groups, style: const TextStyle(fontSize: 12.5)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in groups)
                FilterChip(
                  label: Text('${g['name']}'),
                  selected: sel.contains(_int(g['id'])),
                  visualDensity: VisualDensity.compact,
                  onSelected: (on) => setState(
                    () => u['groups'] = on
                        ? [...sel, _int(g['id'])!]
                        : (sel..remove(_int(g['id']))),
                  ),
                ),
            ],
          ),
          if (u['is_superuser'] != true) ...[
            const SizedBox(height: 14),
            PermissionMatrix(
              perms: _perms(u['user_permissions']),
              inherited: inherited,
              onChanged: (v) => setState(() => u['user_permissions'] = v.toList()),
            ),
          ],
        ];
      },
    ),
  );
}

Future<void> _editGroup(
  BuildContext context,
  WidgetRef ref,
  Json? existing,
) async {
  final s = context.s;
  final g = existing == null
      ? <String, dynamic>{'name': '', 'permissions': <String>[]}
      : _copy(existing);
  g['permissions'] = _perms(g['permissions']).toList();
  await showDialog<bool>(
    context: context,
    builder: (_) => _EditorDialog(
      title: existing == null ? s.newGroup : '${g['name']}',
      canSave: () => '${g['name']}'.trim().isNotEmpty,
      onSave: () => _save(context, ref, 'groups', _int(g['id']), {
        'name': '${g['name']}'.trim(),
        'permissions': g['permissions'],
      }),
      body: (setState) => [
        _Text(g, 'name', s.groupName, onChanged: () => setState(() {})),
        const SizedBox(height: 10),
        PermissionMatrix(
          perms: _perms(g['permissions']),
          onChanged: (v) => setState(() => g['permissions'] = v.toList()),
        ),
      ],
    ),
  );
}


/// Rechte-Codenamen ohne App-Präfix („documents.view_document“ → „view_document“).
Set<String> _perms(Object? v) => {
      if (v is List)
        for (final e in v)
          if (e is String) e.contains('.') ? e.split('.').last : e,
    };
