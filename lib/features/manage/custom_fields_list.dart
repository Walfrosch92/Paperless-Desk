import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/widgets.dart';

typedef _Json = Map<String, dynamic>;

/// Zusatzfelder roh (mit document_count und extra_data).
final customFieldsRawProvider = FutureProvider.autoDispose<List<_Json>>(
  (ref) => ref.watch(clientProvider).rawList('custom_fields'),
);

const kCustomFieldTypes = [
  'string',
  'longtext',
  'url',
  'date',
  'boolean',
  'integer',
  'float',
  'monetary',
  'documentlink',
  'select',
];

IconData customFieldIcon(String t) => switch (t) {
      'date' => Icons.event_outlined,
      'boolean' => Icons.check_box_outlined,
      'integer' || 'float' => Icons.numbers,
      'monetary' => Icons.euro,
      'url' => Icons.link,
      'documentlink' => Icons.description_outlined,
      'select' => Icons.arrow_drop_down_circle_outlined,
      'longtext' => Icons.notes,
      _ => Icons.text_fields,
    };

/// Verwaltung → Zusatzfelder: anlegen, bearbeiten, löschen.
class CustomFieldsList extends ConsumerWidget {
  const CustomFieldsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final list = ref.watch(customFieldsRawProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
        child: Row(children: [
          const Spacer(),
          FilledButton.tonalIcon(
            onPressed: () => editCustomField(context, ref, null),
            icon: const Icon(Icons.add, size: 18),
            label: Text(s.newCustomField),
          ),
        ]),
      ),
      Divider(height: 1, color: surfaces.hairline),
      Expanded(
        child: list.when(
          loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          error: (e, _) => Center(child: Text(errorText(s, e))),
          data: (fields) {
            final sorted = [...fields]
              ..sort((a, b) => '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase()));
            if (sorted.isEmpty) {
              return EmptyState(icon: Icons.dashboard_customize_outlined, title: s.nothingYet);
            }
            return ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: sorted.length,
              separatorBuilder: (_, _) => Divider(height: 1, indent: 24, endIndent: 24, color: surfaces.hairline),
              itemBuilder: (_, i) {
                final f = sorted[i];
                final type = '${f['data_type']}';
                final count = f['document_count'];
                return InkWell(
                  onTap: () => editCustomField(context, ref, f),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                    child: Row(children: [
                      Icon(customFieldIcon(type), size: 18, color: surfaces.muted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${f['name']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                          Text(
                            [s.cfType(type), if (count is int) s.nDocs(count)].join(' · '),
                            style: TextStyle(fontSize: 12, color: surfaces.muted),
                          ),
                        ]),
                      ),
                      ToolButton(
                        icon: Icons.edit_outlined,
                        tooltip: s.editCustomField,
                        onPressed: () => editCustomField(context, ref, f),
                      ),
                      ToolButton(
                        icon: Icons.delete_outline,
                        tooltip: s.delete,
                        onPressed: () => _delete(context, ref, f),
                      ),
                    ]),
                  ),
                );
              },
            );
          },
        ),
      ),
    ]);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, _Json f) async {
    final s = context.s;
    final ok = await confirm(
      context,
      title: s.delete,
      message: s.deleteCustomFieldMsg('${f['name']}'),
      action: s.delete,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(clientProvider).rawDelete('custom_fields', f['id'] as int);
      ref.invalidate(customFieldsRawProvider);
      ref.invalidate(metadataProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(s, e))));
      }
    }
  }
}

String _randomId() {
  const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final r = Random.secure();
  return List.generate(16, (_) => chars[r.nextInt(chars.length)]).join();
}

/// Dialog zum Anlegen/Bearbeiten eines Zusatzfelds.
Future<void> editCustomField(BuildContext context, WidgetRef ref, _Json? existing) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _CustomFieldDialog(existing: existing),
  );
}

class _CustomFieldDialog extends ConsumerStatefulWidget {
  final _Json? existing;
  const _CustomFieldDialog({this.existing});

  @override
  ConsumerState<_CustomFieldDialog> createState() => _CustomFieldDialogState();
}

class _Opt {
  final Object? id; // String (ab 2.15) oder null bei alten Servern
  final TextEditingController label;
  _Opt(this.id, String text) : label = TextEditingController(text: text);
}

class _CustomFieldDialogState extends ConsumerState<_CustomFieldDialog> {
  late final _name = TextEditingController(text: '${widget.existing?['name'] ?? ''}');
  late String _type = '${widget.existing?['data_type'] ?? 'string'}';
  late final _currency = TextEditingController(
    text: '${(widget.existing?['extra_data'] as Map?)?['default_currency'] ?? ''}',
  );
  final _options = <_Opt>[];
  bool _legacyOptions = false; // alte Server: Optionen als reine Texte
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final raw = (widget.existing?['extra_data'] as Map?)?['select_options'];
    if (raw is List) {
      for (final o in raw) {
        if (o is Map) {
          _options.add(_Opt(o['id'], '${o['label'] ?? ''}'));
        } else {
          _legacyOptions = true;
          _options.add(_Opt(null, '$o'));
        }
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _currency.dispose();
    for (final o in _options) {
      o.label.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final extra = <String, dynamic>{};
    if (_type == 'select') {
      final opts = _options.where((o) => o.label.text.trim().isNotEmpty);
      extra['select_options'] = _legacyOptions
          ? [for (final o in opts) o.label.text.trim()]
          : [for (final o in opts) {'id': o.id ?? _randomId(), 'label': o.label.text.trim()}];
    }
    if (_type == 'monetary') {
      final c = _currency.text.trim().toUpperCase();
      extra['default_currency'] = c.isEmpty ? null : c;
    }
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      if (widget.existing == null) 'data_type': _type,
      'extra_data': extra,
    };
    try {
      await ref.read(clientProvider).rawSave('custom_fields', widget.existing?['id'] as int?, data);
      ref.invalidate(customFieldsRawProvider);
      ref.invalidate(metadataProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final isNew = widget.existing == null;
    return AlertDialog(
      title: Text(isNew ? s.newCustomField : s.editCustomField),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: s.name),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: InputDecoration(
                labelText: s.dataType,
                helperText: isNew ? null : s.dataTypeLocked,
              ),
              items: [
                for (final t in kCustomFieldTypes)
                  DropdownMenuItem(
                    value: t,
                    child: Row(children: [
                      Icon(customFieldIcon(t), size: 16, color: surfaces.muted),
                      const SizedBox(width: 8),
                      Text(s.cfType(t)),
                    ]),
                  ),
              ],
              onChanged: isNew ? (v) => setState(() => _type = v ?? 'string') : null,
            ),
            if (_type == 'monetary') ...[
              const SizedBox(height: 14),
              TextField(
                controller: _currency,
                maxLength: 3,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: s.defaultCurrency, helperText: s.defaultCurrencyHint),
              ),
            ],
            if (_type == 'select') ...[
              const SizedBox(height: 16),
              Text(s.selectOptions, style: const TextStyle(fontSize: 12.5)),
              const SizedBox(height: 6),
              for (final (i, o) in _options.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: o.label,
                        decoration: InputDecoration(isDense: true, hintText: '${s.option} ${i + 1}'),
                      ),
                    ),
                    ToolButton(
                      icon: Icons.remove_circle_outline,
                      tooltip: s.delete,
                      onPressed: () => setState(() => _options.removeAt(i).label.dispose()),
                    ),
                  ]),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _options.add(_Opt(null, ''))),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(s.addOption),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12.5)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
          child: Text(s.save),
        ),
      ],
    );
  }
}
