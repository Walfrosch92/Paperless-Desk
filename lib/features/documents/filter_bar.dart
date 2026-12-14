import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/document_query.dart';
import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/pickers.dart';
import '../../shared/widgets.dart';

/// Filterleiste unter dem Suchfeld: aktive Filter als Chips, „+ Filter“,
/// und – wenn verändert – Zurücksetzen / Als Ansicht sichern.
class FilterBar extends ConsumerWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final rules = ref.watch(filterRulesProvider);
    final dirty = ref.watch(filterDirtyProvider);
    final item = ref.watch(sidebarProvider);
    final meta = ref.watch(metaProvider);
    final groups = _groups(context, ref, rules, meta);
    final isView = item is FilterItem && item.kind == FilterKind.view;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _AddFilterButton(),
          for (final g in groups)
            _RuleChip(
              label: g.label,
              onTap: g.edit,
              onRemove: () => ref
                  .read(filterRulesProvider.notifier)
                  .set(ref.read(filterRulesProvider).without(g.types)),
            ),
          if (dirty) ...[
            _LinkButton(
              label: s.resetFilter,
              onTap: () => ref.read(filterRulesProvider.notifier).reset(),
            ),
            if (isView)
              _LinkButton(
                label: s.updateView,
                onTap: () => updateCurrentView(context, ref),
              ),
            _LinkButton(
              label: s.saveAsView,
              strong: true,
              onTap: () => saveCurrentFilterAsView(context, ref),
            ),
          ],
        ],
      ),
    );
  }
}

typedef _Group = ({String label, Set<int> types, VoidCallback? edit});

String _names(Iterable<int> ids, String? Function(int) name) =>
    ids.map((i) => name(i) ?? '#$i').join(', ');

List<_Group> _groups(BuildContext context, WidgetRef ref, List<FilterRule> rules, Metadata meta) {
  final s = context.s;
  final out = <_Group>[];
  final seen = <int>{};
  String? tag(int i) => meta.tags[i]?.name;
  String? corr(int i) => meta.correspondents[i]?.name;
  String? type(int i) => meta.documentTypes[i]?.name;
  String? path(int i) => meta.storagePaths[i]?.name;

  void idGroup(int t, String prefix, String? Function(int) name, Future<void> Function() edit) {
    final ids = rules.ids(t);
    out.add((label: '$prefix ${_names(ids, name)}', types: {t}, edit: edit));
  }

  for (final r in rules) {
    if (!seen.add(r.type)) continue;
    switch (r.type) {
      case Rule.inInbox:
        out.add((label: s.filterInInbox, types: {r.type}, edit: null));
      case Rule.tagsAll:
        idGroup(r.type, s.filterTagsAll.replaceAll(' …', ':'), tag,
            () => editTagRule(context, ref, r.type));
      case Rule.tagsAny:
        idGroup(r.type, s.filterTagsAny.replaceAll(' …', ':'), tag,
            () => editTagRule(context, ref, r.type));
      case Rule.tagsNone:
        idGroup(r.type, s.filterTagsNone.replaceAll(' …', ':'), tag,
            () => editTagRule(context, ref, r.type));
      case Rule.isTagged:
        out.add((
          label: (r.value == '0' || r.value == 'false') ? s.filterUntagged : s.filterTagged,
          types: {r.type},
          edit: null
        ));
      case Rule.correspondent || Rule.correspondentAny:
        idGroup(r.type, s.filterCorrespondentIs.replaceAll(' …', ':'), corr,
            () => editNamedRule(context, ref, NamedKind.correspondent, Rule.correspondentAny));
      case Rule.correspondentNone:
        idGroup(r.type, s.filterCorrespondentNot.replaceAll(' …', ':'), corr,
            () => editNamedRule(context, ref, NamedKind.correspondent, r.type));
      case Rule.documentType || Rule.documentTypeAny:
        idGroup(r.type, s.filterTypeIs.replaceAll(' …', ':'), type,
            () => editNamedRule(context, ref, NamedKind.documentType, Rule.documentTypeAny));
      case Rule.documentTypeNone:
        idGroup(r.type, s.filterTypeNot.replaceAll(' …', ':'), type,
            () => editNamedRule(context, ref, NamedKind.documentType, r.type));
      case Rule.storagePath || Rule.storagePathAny:
        idGroup(r.type, s.filterPathIs.replaceAll(' …', ':'), path,
            () => editNamedRule(context, ref, NamedKind.storagePath, Rule.storagePathAny));
      case Rule.storagePathNone:
        idGroup(r.type, s.filterPathNot.replaceAll(' …', ':'), path,
            () => editNamedRule(context, ref, NamedKind.storagePath, r.type));
      case Rule.createdAfter || Rule.createdBefore || Rule.createdFrom || Rule.createdTo:
        seen.addAll(const [Rule.createdAfter, Rule.createdBefore, Rule.createdFrom, Rule.createdTo]);
        final range = _range(context, rules, Rule.createdAfter, Rule.createdBefore,
            Rule.createdFrom, Rule.createdTo);
        out.add((
          label: s.createdRange(range),
          types: const {Rule.createdAfter, Rule.createdBefore, Rule.createdFrom, Rule.createdTo},
          edit: () => editDateRule(context, ref),
        ));
      case Rule.addedAfter || Rule.addedBefore || Rule.addedFrom || Rule.addedTo:
        seen.addAll(const [Rule.addedAfter, Rule.addedBefore, Rule.addedFrom, Rule.addedTo]);
        final range = _range(context, rules, Rule.addedAfter, Rule.addedBefore,
            Rule.addedFrom, Rule.addedTo);
        out.add((
          label: s.addedRange(range),
          types: const {Rule.addedAfter, Rule.addedBefore, Rule.addedFrom, Rule.addedTo},
          edit: () => editDateRule(context, ref),
        ));
      case Rule.asnIsNull:
        out.add((
          label: (r.value == '0' || r.value == 'false') ? s.filterHasAsn : s.filterNoAsn,
          types: {r.type},
          edit: null
        ));
      case Rule.moreLike:
        final id = int.tryParse(r.value ?? '');
        final title = ref.read(documentListProvider).value?.items
                .where((d) => d.id == id)
                .firstOrNull
                ?.title ??
            '#${r.value}';
        out.add((label: s.similarTo(title), types: {r.type}, edit: null));
      case Rule.owner:
        out.add((
          label: '${s.owner}: ${r.value == '${ref.read(clientProvider).info.userId}' ? s.filterOwnerMe.split(': ').last : '#${r.value}'}',
          types: {r.type},
          edit: null
        ));
      case Rule.ownerIsNull:
        out.add((label: s.filterNoOwner, types: {r.type}, edit: null));
      case Rule.customFieldQuery:
        out.add((
          label: _customFieldLabel(context, meta, r.value),
          types: {r.type},
          edit: () => editCustomFieldRule(context, ref),
        ));
      case Rule.titleContains ||
            Rule.contentContains ||
            Rule.titleContent ||
            Rule.fulltext ||
            Rule.simpleTitle ||
            Rule.simpleText:
        out.add((label: s.textRule(r.value ?? ''), types: {r.type}, edit: null));
      default:
        out.add((label: s.ruleN(r.type), types: {r.type}, edit: null));
    }
  }
  return out;
}

/// „ab 1. Jan. 2026 bis 31. Dez. 2026“ – aus „nach“/„vor“ (exklusiv) oder
/// „von“/„bis“ (inklusiv).
String _range(BuildContext context, List<FilterRule> rules, int after, int before, int from, int to) {
  final s = context.s;
  DateTime? start = parseDay(rules.value(from));
  final a = parseDay(rules.value(after));
  if (start == null && a != null) start = a.add(const Duration(days: 1));
  DateTime? end = parseDay(rules.value(to));
  final b = parseDay(rules.value(before));
  if (end == null && b != null) end = b.subtract(const Duration(days: 1));
  return [
    if (start != null) s.fromDate(formatDate(context, start)),
    if (end != null) s.toDate(formatDate(context, end)),
  ].join(' ');
}

String _customFieldLabel(BuildContext context, Metadata meta, String? raw) {
  final s = context.s;
  try {
    final q = jsonDecode(raw ?? '');
    if (q is List && q.length == 3 && q[0] is! String) {
      final f = meta.customFields[q[0]]?.name ?? '#${q[0]}';
      return switch (q[1]) {
        'exists' => '$f ${s.cfExists}',
        'icontains' => '$f ${s.cfContains} „${q[2]}“',
        _ => '$f = ${q[2]}',
      };
    }
  } catch (_) {}
  return s.filterCustomField.replaceAll(' …', '');
}

class _AddFilterButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final meta = ref.watch(metaProvider);
    final rules = ref.watch(filterRulesProvider);
    final notifier = ref.read(filterRulesProvider.notifier);
    MenuItemButton item(IconData icon, String label, VoidCallback? onPressed) =>
        MenuItemButton(
          leadingIcon: Icon(icon, size: 17),
          onPressed: onPressed,
          child: Text(label),
        );
    final userId = ref.read(clientProvider).info.userId;
    return MenuAnchor(
      builder: (_, c, _) => _ChipShell(
        onTap: () => c.isOpen ? c.close() : c.open(),
        dashed: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.filter_list, size: 15, color: Theme.of(context).colorScheme.accentText),
          const SizedBox(width: 4),
          Text(s.filter,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.accentText)),
        ]),
      ),
      menuChildren: [
        item(Icons.sell_outlined, s.filterTagsAll, () => editTagRule(context, ref, Rule.tagsAll)),
        item(Icons.sell_outlined, s.filterTagsAny, () => editTagRule(context, ref, Rule.tagsAny)),
        item(Icons.label_off_outlined, s.filterTagsNone,
            () => editTagRule(context, ref, Rule.tagsNone)),
        item(Icons.label_off_outlined, s.filterUntagged,
            () => notifier.set(rules.withValue(Rule.isTagged, '0'))),
        const Divider(),
        item(Icons.person_outline, s.filterCorrespondentIs,
            () => editNamedRule(context, ref, NamedKind.correspondent, Rule.correspondentAny)),
        item(Icons.person_off_outlined, s.filterCorrespondentNot,
            () => editNamedRule(context, ref, NamedKind.correspondent, Rule.correspondentNone)),
        item(Icons.description_outlined, s.filterTypeIs,
            () => editNamedRule(context, ref, NamedKind.documentType, Rule.documentTypeAny)),
        item(Icons.description_outlined, s.filterTypeNot,
            () => editNamedRule(context, ref, NamedKind.documentType, Rule.documentTypeNone)),
        if (meta.storagePaths.isNotEmpty) ...[
          item(Icons.folder_outlined, s.filterPathIs,
              () => editNamedRule(context, ref, NamedKind.storagePath, Rule.storagePathAny)),
          item(Icons.folder_off_outlined, s.filterPathNot,
              () => editNamedRule(context, ref, NamedKind.storagePath, Rule.storagePathNone)),
        ],
        const Divider(),
        item(Icons.date_range_outlined, s.filterDates, () => editDateRule(context, ref)),
        if (meta.customFields.isNotEmpty)
          item(Icons.tune, s.filterCustomField, () => editCustomFieldRule(context, ref)),
        const Divider(),
        item(Icons.inbox_outlined, s.filterInInbox,
            () => notifier.set(rules.withValue(Rule.inInbox, 'true'))),
        item(Icons.tag, s.filterNoAsn, () => notifier.set(rules.withValue(Rule.asnIsNull, '1'))),
        item(Icons.tag, s.filterHasAsn, () => notifier.set(rules.withValue(Rule.asnIsNull, '0'))),
        if (userId != null)
          item(Icons.person_pin_outlined, s.filterOwnerMe,
              () => notifier.set(rules.withValue(Rule.owner, '$userId'))),
        item(Icons.no_accounts_outlined, s.filterNoOwner,
            () => notifier.set(rules.withValue(Rule.ownerIsNull, '1'))),
      ],
    );
  }
}

class _ChipShell extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool dashed;
  final bool active;
  const _ChipShell({required this.child, this.onTap, this.dashed = false, this.active = false});

  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: active ? scheme.accentText.withValues(alpha: 0.12) : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
            color: active
                ? scheme.accentText.withValues(alpha: 0.45)
                : dashed
                    ? scheme.accentText.withValues(alpha: 0.4)
                    : surfaces.hairline),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: child,
        ),
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final VoidCallback onRemove;
  const _RuleChip({required this.label, this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _ChipShell(
      active: true,
      onTap: onTap,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 230),
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: scheme.accentText, fontWeight: FontWeight.w500)),
        ),
        const SizedBox(width: 4),
        InkWell(
          customBorder: const CircleBorder(),
          onTap: onRemove,
          child: Icon(Icons.close, size: 14, color: scheme.accentText),
        ),
      ]),
    );
  }
}

class _LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool strong;
  const _LinkButton({required this.label, required this.onTap, this.strong = false});

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 28),
          textStyle: TextStyle(fontSize: 12, fontWeight: strong ? FontWeight.w600 : FontWeight.w400),
        ),
        child: Text(label),
      );
}

// ---------------------------------------------------------------------------
// Bearbeiten einzelner Filter
// ---------------------------------------------------------------------------

Future<void> editTagRule(BuildContext context, WidgetRef ref, int type) async {
  final s = context.s;
  final meta = ref.read(metaProvider);
  final rules = ref.read(filterRulesProvider);
  final r = await showSearchPicker(
    context,
    title: switch (type) {
      Rule.tagsAll => s.filterTagsAll,
      Rule.tagsAny => s.filterTagsAny,
      _ => s.filterTagsNone,
    }
        .replaceAll(' …', ''),
    multi: true,
    selected: rules.ids(type).toSet(),
    entries: [
      for (final t in meta.tagList) PickerEntry(t.id, t.name, color: t.color, count: t.documentCount),
    ],
  );
  if (r == null) return;
  ref.read(filterRulesProvider.notifier).set(ref.read(filterRulesProvider).withIds(type, r));
}

Future<void> editNamedRule(BuildContext context, WidgetRef ref, NamedKind kind, int type) async {
  final s = context.s;
  final meta = ref.read(metaProvider);
  final rules = ref.read(filterRulesProvider);
  final list = switch (kind) {
    NamedKind.correspondent => meta.correspondentList,
    NamedKind.documentType => meta.documentTypeList,
    NamedKind.storagePath => meta.storagePathList,
  };
  // Einzelregel (alte Ansichten) wird beim Bearbeiten zur Liste.
  final single = switch (kind) {
    NamedKind.correspondent => Rule.correspondent,
    NamedKind.documentType => Rule.documentType,
    NamedKind.storagePath => Rule.storagePath,
  };
  final current = {...rules.ids(type), ...rules.ids(single)};
  final r = await showSearchPicker(
    context,
    title: switch ((kind, type)) {
      (NamedKind.correspondent, Rule.correspondentNone) => s.filterCorrespondentNot,
      (NamedKind.correspondent, _) => s.filterCorrespondentIs,
      (NamedKind.documentType, Rule.documentTypeNone) => s.filterTypeNot,
      (NamedKind.documentType, _) => s.filterTypeIs,
      (NamedKind.storagePath, Rule.storagePathNone) => s.filterPathNot,
      (NamedKind.storagePath, _) => s.filterPathIs,
    }
        .replaceAll(' …', ''),
    multi: true,
    selected: current,
    entries: [for (final o in list) PickerEntry(o.id, o.name, count: o.documentCount)],
  );
  if (r == null) return;
  final base = ref.read(filterRulesProvider);
  final cleaned = type == Rule.correspondentAny ||
          type == Rule.documentTypeAny ||
          type == Rule.storagePathAny
      ? base.without([single])
      : base;
  ref.read(filterRulesProvider.notifier).set(cleaned.withIds(type, r));
}

Future<void> editDateRule(BuildContext context, WidgetRef ref) async {
  final rules = ref.read(filterRulesProvider);
  DateTime? read(int after, int from) =>
      parseDay(rules.value(from)) ?? parseDay(rules.value(after))?.add(const Duration(days: 1));
  DateTime? readEnd(int before, int to) =>
      parseDay(rules.value(to)) ?? parseDay(rules.value(before))?.subtract(const Duration(days: 1));
  final result = await showDialog<_Dates>(
    context: context,
    builder: (_) => _DateDialog(
      _Dates(
        read(Rule.createdAfter, Rule.createdFrom),
        readEnd(Rule.createdBefore, Rule.createdTo),
        read(Rule.addedAfter, Rule.addedFrom),
        readEnd(Rule.addedBefore, Rule.addedTo),
      ),
    ),
  );
  if (result == null) return;
  var next = ref.read(filterRulesProvider).without(const [
    Rule.createdAfter, Rule.createdBefore, Rule.createdFrom, Rule.createdTo,
    Rule.addedAfter, Rule.addedBefore, Rule.addedFrom, Rule.addedTo,
  ]);
  // „nach Vortag“ / „vor Folgetag“ – funktioniert mit allen Paperless-Versionen.
  if (result.createdFrom != null) next = next.withValue(Rule.createdAfter, dayBefore(result.createdFrom!));
  if (result.createdTo != null) next = next.withValue(Rule.createdBefore, dayAfter(result.createdTo!));
  if (result.addedFrom != null) next = next.withValue(Rule.addedAfter, dayBefore(result.addedFrom!));
  if (result.addedTo != null) next = next.withValue(Rule.addedBefore, dayAfter(result.addedTo!));
  ref.read(filterRulesProvider.notifier).set(next);
}

class _Dates {
  final DateTime? createdFrom, createdTo, addedFrom, addedTo;
  const _Dates(this.createdFrom, this.createdTo, this.addedFrom, this.addedTo);
}

class _DateDialog extends StatefulWidget {
  final _Dates initial;
  const _DateDialog(this.initial);
  @override
  State<_DateDialog> createState() => _DateDialogState();
}

class _DateDialogState extends State<_DateDialog> {
  late DateTime? cf = widget.initial.createdFrom,
      ct = widget.initial.createdTo,
      af = widget.initial.addedFrom,
      at = widget.initial.addedTo;

  Widget _field(String label, DateTime? v, ValueChanged<DateTime?> set) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(kRadius),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: v ?? DateTime.now(),
            firstDate: DateTime(1900),
            lastDate: DateTime(2100),
          );
          if (d != null) setState(() => set(d));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: v == null
                ? const Icon(Icons.event_outlined, size: 18)
                : IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => set(null)),
                  ),
          ),
          child: Text(v == null ? '–' : formatDate(context, v)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final t = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(s.filterDates.replaceAll(' …', '')),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.created, style: t.titleSmall),
          const SizedBox(height: 8),
          Row(children: [
            _field(s.from, cf, (d) => cf = d),
            const SizedBox(width: 10),
            _field(s.to, ct, (d) => ct = d),
          ]),
          const SizedBox(height: 18),
          Text(s.added, style: t.titleSmall),
          const SizedBox(height: 8),
          Row(children: [
            _field(s.from, af, (d) => af = d),
            const SizedBox(width: 10),
            _field(s.to, at, (d) => at = d),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, _Dates(cf, ct, af, at)),
          child: Text(s.apply),
        ),
      ],
    );
  }
}

Future<void> editCustomFieldRule(BuildContext context, WidgetRef ref) async {
  final meta = ref.read(metaProvider);
  final fields = meta.customFields.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  if (fields.isEmpty) return;
  final r = await showDialog<String>(
    context: context,
    builder: (_) => _CustomFieldDialog(fields: fields),
  );
  if (r == null) return;
  ref
      .read(filterRulesProvider.notifier)
      .set(ref.read(filterRulesProvider).withValue(Rule.customFieldQuery, r));
}

class _CustomFieldDialog extends StatefulWidget {
  final List<CustomField> fields;
  const _CustomFieldDialog({required this.fields});
  @override
  State<_CustomFieldDialog> createState() => _CustomFieldDialogState();
}

class _CustomFieldDialogState extends State<_CustomFieldDialog> {
  late int field = widget.fields.first.id;
  String op = 'exists';
  final _value = TextEditingController();

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AlertDialog(
      title: Text(s.filterCustomField.replaceAll(' …', '')),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<int>(
            initialValue: field,
            decoration: InputDecoration(labelText: s.field),
            items: [
              for (final f in widget.fields) DropdownMenuItem(value: f.id, child: Text(f.name)),
            ],
            onChanged: (v) => setState(() => field = v ?? field),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'exists', label: Text(s.cfExists)),
              ButtonSegment(value: 'icontains', label: Text(s.cfContains)),
              ButtonSegment(value: 'exact', label: Text(s.cfEquals)),
            ],
            selected: {op},
            onSelectionChanged: (v) => setState(() => op = v.first),
          ),
          if (op != 'exists') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _value,
              autofocus: true,
              decoration: InputDecoration(labelText: s.value),
            ),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: () {
            // custom_field_query: [Feld-ID, Operator, Wert]
            final q = op == 'exists'
                ? [field, 'exists', true]
                : [field, op, _value.text.trim()];
            Navigator.pop(context, jsonEncode(q));
          },
          child: Text(s.apply),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Ansichten sichern
// ---------------------------------------------------------------------------

Future<void> saveCurrentFilterAsView(BuildContext context, WidgetRef ref) async {
  final s = context.s;
  final r = await showViewDialog(context, title: s.saveAsView.replaceAll(' …', ''));
  if (r == null || !context.mounted) return;
  final query = ref.read(queryProvider);
  try {
    final view = await ref.read(metadataProvider.notifier).saveView(null, {
      'name': r.name,
      'show_on_dashboard': false,
      'show_in_sidebar': r.sidebar,
      'sort_field': query.sort.api,
      'sort_reverse': query.descending,
      'filter_rules': [for (final rule in ref.read(filterRulesProvider)) rule.toJson()],
    });
    ref.read(sidebarProvider.notifier).select(FilterItem(FilterKind.view, view.id));
    if (context.mounted) showMessage(context, s.viewSaved);
  } catch (e) {
    if (context.mounted) showMessage(context, errorText(s, e), error: true);
  }
}

Future<void> updateCurrentView(BuildContext context, WidgetRef ref) async {
  final s = context.s;
  final item = ref.read(sidebarProvider);
  if (item is! FilterItem || item.kind != FilterKind.view) return;
  final query = ref.read(queryProvider);
  final rules = ref.read(filterRulesProvider);
  try {
    await ref.read(metadataProvider.notifier).saveView(item.id, {
      'sort_field': query.sort.api,
      'sort_reverse': query.descending,
      'filter_rules': [for (final rule in rules) rule.toJson()],
    });
    // Die Ansicht hat jetzt diese Regeln – Filter gilt als unverändert.
    ref.read(filterRulesProvider.notifier).set(rules);
    if (context.mounted) showMessage(context, s.viewUpdated);
  } catch (e) {
    if (context.mounted) showMessage(context, errorText(s, e), error: true);
  }
}

/// Name + „in Seitenleiste“ abfragen.
Future<({String name, bool sidebar})?> showViewDialog(BuildContext context,
    {required String title, String name = '', bool sidebar = true}) {
  final ctrl = TextEditingController(text: name);
  var side = sidebar;
  final s = context.s;
  return showDialog<({String name, bool sidebar})>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        void submit() {
          if (ctrl.text.trim().isEmpty) return;
          Navigator.pop(c, (name: ctrl.text.trim(), sidebar: side));
        }

        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration: InputDecoration(labelText: s.viewName),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: side,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(s.showInSidebar),
                onChanged: (v) => setState(() => side = v ?? true),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(s.cancel)),
            ListenableBuilder(
              listenable: ctrl,
              builder: (_, _) => FilledButton(
                onPressed: ctrl.text.trim().isEmpty ? null : submit,
                child: Text(s.save),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// „Ähnliche Dokumente“ zu einem Dokument zeigen.
void showSimilar(WidgetRef ref, int docId) {
  ref.read(sidebarProvider.notifier).select(const AllItem());
  ref
      .read(filterRulesProvider.notifier)
      .set([FilterRule(Rule.moreLike, '$docId')]);
}
