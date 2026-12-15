import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/api/paperless_client.dart';
import '../../core/state/chat.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/pickers.dart';
import '../../shared/widgets.dart';
import 'document_actions.dart';
import 'unsaved_changes.dart';

/// Speichern per ⌘/Strg+S – die Detailansicht ruft das auf.
final saveMetadataIntent = ValueNotifier<int>(0);

/// Beste Vorschläge auf einmal übernehmen (Posteingang-Modus).
final applySuggestionsIntent = ValueNotifier<int>(0);

/// Metadaten bearbeiten: Titel, Datum, Korrespondent, Typ, Speicherpfad,
/// Tags, ASN und benutzerdefinierte Felder. Vorschläge von Paperless
/// erscheinen oben und lassen sich mit einem Klick übernehmen.
class MetadataEditor extends ConsumerStatefulWidget {
  final Document doc;
  const MetadataEditor({super.key, required this.doc});

  @override
  ConsumerState<MetadataEditor> createState() => _MetadataEditorState();
}

class _MetadataEditorState extends ConsumerState<MetadataEditor>
    with AutomaticKeepAliveClientMixin {
  // Entwurf bleibt beim Wechsel zwischen den Inspektor-Tabs erhalten.
  @override
  bool get wantKeepAlive => true;

  late TextEditingController _title;
  late TextEditingController _asn;
  DateTime? _created;
  int? _correspondent;
  int? _documentType;
  int? _storagePath;
  late List<int> _tags;
  late List<CustomFieldValue> _fields;
  bool _saving = false;

  /// KI-Vorschläge (Paperless AI): null = nicht angefragt.
  AsyncValue<AiSuggestions>? _ai;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController();
    _asn = TextEditingController();
    _load(widget.doc);
    saveMetadataIntent.addListener(_onSaveIntent);
    applySuggestionsIntent.addListener(_applyBest);
    UnsavedChanges.instance.add(_pending);
  }

  late final _pending = PendingEdit(
    isDirty: () => mounted && _dirty,
    save: _save,
    discard: () {
      if (mounted) setState(() => _load(widget.doc));
    },
  );

  @override
  void didUpdateWidget(MetadataEditor old) {
    super.didUpdateWidget(old);
    if (old.doc.id != widget.doc.id || old.doc.modified != widget.doc.modified) {
      _load(widget.doc);
    }
    if (old.doc.id != widget.doc.id) _ai = null;
  }

  @override
  void dispose() {
    saveMetadataIntent.removeListener(_onSaveIntent);
    applySuggestionsIntent.removeListener(_applyBest);
    UnsavedChanges.instance.remove(_pending);
    _title.dispose();
    _asn.dispose();
    super.dispose();
  }

  /// Leere Felder mit dem jeweils ersten Vorschlag füllen, Tags ergänzen.
  void _applyBest() {
    if (!mounted) return;
    final sg = ref.read(suggestionsProvider(widget.doc.id)).value;
    if (sg == null) return;
    final meta = ref.read(metaProvider);
    setState(() {
      _correspondent ??= sg.correspondents.where((id) => meta.correspondents[id] != null).firstOrNull;
      _documentType ??= sg.documentTypes.where((id) => meta.documentTypes[id] != null).firstOrNull;
      _storagePath ??= sg.storagePaths.where((id) => meta.storagePaths[id] != null).firstOrNull;
      for (final id in sg.tags) {
        final t = meta.tags[id];
        if (t != null && !t.isInbox && !_tags.contains(id)) _tags.add(id);
      }
    });
  }

  void _onSaveIntent() {
    if (_dirty && !_saving) _save();
  }

  void _load(Document d) {
    _title.text = d.title;
    _asn.text = d.asn?.toString() ?? '';
    _created = d.created;
    _correspondent = d.correspondent;
    _documentType = d.documentType;
    _storagePath = d.storagePath;
    _tags = [...d.tags];
    _fields = [...d.customFields];
  }

  bool get _dirty {
    final d = widget.doc;
    return _title.text != d.title ||
        _asn.text != (d.asn?.toString() ?? '') ||
        !_sameDay(_created, d.created) ||
        _correspondent != d.correspondent ||
        _documentType != d.documentType ||
        _storagePath != d.storagePath ||
        !const SetEquality<int>().equals(_tags.toSet(), d.tags.toSet()) ||
        !_sameFields(_fields, d.customFields);
  }

  static bool _sameDay(DateTime? a, DateTime? b) =>
      (a == null && b == null) ||
      (a != null && b != null && a.year == b.year && a.month == b.month && a.day == b.day);

  static bool _sameFields(List<CustomFieldValue> a, List<CustomFieldValue> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].field != b[i].field || '${a[i].value}' != '${b[i].value}') return false;
    }
    return true;
  }

  /// true = gespeichert (oder nichts zu speichern).
  Future<bool> _save() async {
    final s = context.s;
    final d = widget.doc;
    final patch = <String, dynamic>{};
    if (_title.text != d.title) patch['title'] = _title.text.trim();
    if (_asn.text != (d.asn?.toString() ?? '')) {
      final v = _asn.text.trim();
      patch['archive_serial_number'] = v.isEmpty ? null : int.tryParse(v);
    }
    if (!_sameDay(_created, d.created) && _created != null) {
      patch['created'] = formatApiDate(_created!);
    }
    if (_correspondent != d.correspondent) patch['correspondent'] = _correspondent;
    if (_documentType != d.documentType) patch['document_type'] = _documentType;
    if (_storagePath != d.storagePath) patch['storage_path'] = _storagePath;
    if (!const SetEquality<int>().equals(_tags.toSet(), d.tags.toSet())) {
      patch['tags'] = _tags;
    }
    if (!_sameFields(_fields, d.customFields)) {
      patch['custom_fields'] = _fields.map((f) => f.toJson()).toList();
    }
    if (patch.isEmpty) return true;
    setState(() => _saving = true);
    try {
      final updated = await ref.read(clientProvider).updateDocument(d.id, patch);
      if (!mounted) return true;
      DocumentActions(context, ref).applyUpdated(updated);
      showMessage(context, s.saved);
      return true;
    } catch (e) {
      if (mounted) showMessage(context, errorText(s, e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = context.s;
    final meta = ref.watch(metaProvider);
    final surfaces = Surfaces.of(context);
    final suggestions = ref.watch(suggestionsProvider(widget.doc.id)).value;
    final dirty = _dirty;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            _suggestionBox(context, meta, suggestions ?? const Suggestions(),
                ref.watch(aiEnabledProvider)),
            _Label(s.title),
            TextField(
              controller: _title,
              onChanged: (_) => setState(() {}),
              maxLines: null,
              style: const TextStyle(fontSize: 13),
            ),
            _Label(s.dateCreated),
            _FieldButton(
              icon: Icons.event_outlined,
              text: _created == null ? null : formatDate(context, _created),
              placeholder: s.none,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _created ?? DateTime.now(),
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _created = d);
              },
            ),
            _Label(s.correspondent),
            _namedField(NamedKind.correspondent, _correspondent, meta,
                (v) => _correspondent = v, Icons.person_outline),
            _Label(s.documentType),
            _namedField(NamedKind.documentType, _documentType, meta,
                (v) => _documentType = v, Icons.description_outlined),
            _Label(s.storagePath),
            _namedField(NamedKind.storagePath, _storagePath, meta,
                (v) => _storagePath = v, Icons.folder_outlined),
            _Label(s.tags),
            Wrap(spacing: 5, runSpacing: 5, children: [
              for (final id in _tags)
                if (meta.tags[id] != null)
                  TagChip(meta.tags[id]!,
                      onDeleted: () => setState(() => _tags.remove(id))),
              ActionChip(
                avatar: const Icon(Icons.add, size: 15),
                label: Text(s.addTag),
                labelStyle: const TextStyle(fontSize: 12),
                visualDensity: VisualDensity.compact,
                shape: const StadiumBorder(),
                side: BorderSide(color: surfaces.hairline),
                onPressed: () async {
                  final r = await pickTags(context, ref, _tags.toSet());
                  if (r != null) {
                    setState(() => _tags = [
                          ..._tags.where(r.contains),
                          ...r.where((t) => !_tags.contains(t)),
                        ]);
                  }
                },
              ),
            ]),
            _Label(s.asn),
            TextField(
              controller: _asn,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 13),
            ),
            if (meta.customFields.isNotEmpty) ..._customFields(context, meta),
            const SizedBox(height: 18),
            _Info(doc: widget.doc),
          ],
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 160),
        child: dirty
            ? Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: surfaces.hairline)),
                ),
                child: Row(children: [
                  TextButton(
                    onPressed: _saving ? null : () => setState(() => _load(widget.doc)),
                    child: Text(s.discard),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 16, height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(s.save),
                  ),
                ]),
              )
            : const SizedBox(width: double.infinity),
      ),
    ]);
  }

  Widget _namedField(NamedKind kind, int? value, Metadata meta,
      void Function(int?) set, IconData icon) {
    return _FieldButton(
      icon: icon,
      text: namedLabel(meta, kind, value),
      placeholder: context.s.none,
      onTap: () async {
        final r = await pickNamed(context, ref, kind, value);
        if (r != null) setState(() => set(r.id));
      },
    );
  }

  // --- Vorschläge ----------------------------------------------------------

  Future<void> _askAi() async {
    setState(() => _ai = const AsyncLoading());
    try {
      final r = await ref.read(clientProvider).aiSuggestions(widget.doc.id);
      if (mounted) setState(() => _ai = AsyncData(r));
    } catch (e, st) {
      if (mounted) setState(() => _ai = AsyncError(e, st));
    }
  }

  /// Neuen Tag/Korrespondent/Typ anlegen und übernehmen.
  Future<void> _createAndApply(String kind, String name) async {
    try {
      final notifier = ref.read(metadataProvider.notifier);
      switch (kind) {
        case 'tag':
          final t = await notifier.createTag(name);
          setState(() => _tags.add(t.id));
        case 'correspondent':
          final o = await notifier.createNamed(NamedKind.correspondent, name);
          setState(() => _correspondent = o.id);
        case 'type':
          final o = await notifier.createNamed(NamedKind.documentType, name);
          setState(() => _documentType = o.id);
      }
    } catch (e) {
      if (mounted) showMessage(context, errorText(context.s, e), error: true);
    }
  }

  List<Widget> _aiChips(BuildContext context, Metadata meta, AiSuggestions ai) {
    final chips = <Widget>[];
    if (ai.title != null && ai.title != _title.text) {
      chips.add(_SuggestChip(
          icon: Icons.title,
          label: ai.title!,
          onTap: () => setState(() => _title.text = ai.title!)));
    }
    for (final id in ai.correspondents.take(2)) {
      if (id == _correspondent || meta.correspondents[id] == null) continue;
      chips.add(_SuggestChip(
          icon: Icons.person_outline,
          label: meta.correspondents[id]!.name,
          onTap: () => setState(() => _correspondent = id)));
    }
    for (final n in ai.newCorrespondents.take(2)) {
      chips.add(_SuggestChip(
          icon: Icons.person_add_alt,
          label: n,
          isNew: true,
          onTap: () => _createAndApply('correspondent', n)));
    }
    for (final id in ai.documentTypes.take(2)) {
      if (id == _documentType || meta.documentTypes[id] == null) continue;
      chips.add(_SuggestChip(
          icon: Icons.description_outlined,
          label: meta.documentTypes[id]!.name,
          onTap: () => setState(() => _documentType = id)));
    }
    for (final n in ai.newDocumentTypes.take(2)) {
      chips.add(_SuggestChip(
          icon: Icons.note_add_outlined,
          label: n,
          isNew: true,
          onTap: () => _createAndApply('type', n)));
    }
    for (final id in ai.storagePaths.take(1)) {
      if (id == _storagePath || meta.storagePaths[id] == null) continue;
      chips.add(_SuggestChip(
          icon: Icons.folder_outlined,
          label: meta.storagePaths[id]!.name,
          onTap: () => setState(() => _storagePath = id)));
    }
    for (final id in ai.tags) {
      final t = meta.tags[id];
      if (t == null || _tags.contains(id)) continue;
      chips.add(TagChip(t, outlined: true, onTap: () => setState(() => _tags.add(id))));
    }
    for (final n in ai.newTags) {
      chips.add(_SuggestChip(
          icon: Icons.sell_outlined,
          label: n,
          isNew: true,
          onTap: () => _createAndApply('tag', n)));
    }
    for (final d in ai.dates.take(2)) {
      if (_sameDay(d, _created)) continue;
      chips.add(_SuggestChip(
          icon: Icons.event_outlined,
          label: formatDate(context, d),
          onTap: () => setState(() => _created = d)));
    }
    return chips;
  }

  Widget _suggestionBox(BuildContext context, Metadata meta, Suggestions sg, bool aiEnabled) {
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    final chips = <Widget>[];

    for (final id in sg.correspondents.take(2)) {
      if (id == _correspondent || meta.correspondents[id] == null) continue;
      chips.add(_SuggestChip(
          icon: Icons.person_outline,
          label: meta.correspondents[id]!.name,
          onTap: () => setState(() => _correspondent = id)));
    }
    for (final id in sg.documentTypes.take(2)) {
      if (id == _documentType || meta.documentTypes[id] == null) continue;
      chips.add(_SuggestChip(
          icon: Icons.description_outlined,
          label: meta.documentTypes[id]!.name,
          onTap: () => setState(() => _documentType = id)));
    }
    for (final id in sg.storagePaths.take(1)) {
      if (id == _storagePath || meta.storagePaths[id] == null) continue;
      chips.add(_SuggestChip(
          icon: Icons.folder_outlined,
          label: meta.storagePaths[id]!.name,
          onTap: () => setState(() => _storagePath = id)));
    }
    for (final id in sg.tags) {
      final t = meta.tags[id];
      if (t == null || _tags.contains(id) || t.isInbox) continue;
      chips.add(TagChip(t, outlined: true, onTap: () => setState(() => _tags.add(id))));
    }
    for (final d in sg.dates.take(2)) {
      if (_sameDay(d, _created)) continue;
      chips.add(_SuggestChip(
          icon: Icons.event_outlined,
          label: formatDate(context, d),
          onTap: () => setState(() => _created = d)));
    }
    if (chips.isEmpty && !aiEnabled) return const SizedBox.shrink();
    final ai = _ai;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(kRadius),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.auto_awesome_outlined, size: 15, color: scheme.accentText),
          const SizedBox(width: 6),
          Expanded(
            child: Text(s.suggestions,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: scheme.accentText)),
          ),
          if (aiEnabled && ai == null)
            TextButton.icon(
              onPressed: _askAi,
              style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              icon: const Icon(Icons.auto_awesome, size: 14),
              label: Text(s.askAi),
            ),
        ]),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 5, runSpacing: 5, children: chips),
        ],
        if (ai != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            Icon(Icons.auto_awesome, size: 13, color: scheme.accentText),
            const SizedBox(width: 5),
            Text(s.aiSuggestions,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: scheme.accentText)),
          ]),
          const SizedBox(height: 6),
          switch (ai) {
            AsyncData(:final value) => () {
                final aiChips = _aiChips(context, meta, value);
                return aiChips.isEmpty
                    ? Text(s.aiNothingNew, style: TextStyle(fontSize: 12, color: Surfaces.of(context).muted))
                    : Wrap(spacing: 5, runSpacing: 5, children: aiChips);
              }(),
            AsyncError(:final error) => Text(errorText(s, error),
                style: TextStyle(fontSize: 12, color: scheme.error)),
            _ => Row(children: [
                const SizedBox(
                    width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 8),
                Text(s.aiThinking,
                    style: TextStyle(fontSize: 12, color: Surfaces.of(context).muted)),
              ]),
          },
        ],
      ]),
    );
  }

  // --- Benutzerdefinierte Felder ------------------------------------------

  List<Widget> _customFields(BuildContext context, Metadata meta) {
    final s = context.s;
    final present = _fields.map((f) => f.field).toSet();
    final missing =
        meta.customFields.values.where((f) => !present.contains(f.id)).toList();
    return [
      const SizedBox(height: 8),
      SectionLabel(s.customFields,
          trailing: missing.isEmpty
              ? null
              : MenuAnchor(
                  builder: (_, c, _) => ToolButton(
                    icon: Icons.add,
                    tooltip: s.addField,
                    onPressed: () => c.isOpen ? c.close() : c.open(),
                  ),
                  menuChildren: [
                    for (final f in missing)
                      MenuItemButton(
                        onPressed: () => setState(
                            () => _fields.add(CustomFieldValue(f.id, null))),
                        child: Text(f.name),
                      ),
                  ],
                )),
      for (var i = 0; i < _fields.length; i++)
        if (meta.customFields[_fields[i].field] != null)
          _CustomFieldInput(
            key: ValueKey('cf-${widget.doc.id}-${_fields[i].field}'),
            field: meta.customFields[_fields[i].field]!,
            value: _fields[i].value,
            onChanged: (v) =>
                setState(() => _fields[i] = CustomFieldValue(_fields[i].field, v)),
            onRemove: () => setState(() => _fields.removeAt(i)),
          ),
    ];
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 5),
        child: Text(text,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Surfaces.of(context).muted)),
      );
}

/// Feld, das wie ein Eingabefeld aussieht, aber eine Auswahl öffnet.
class _FieldButton extends StatelessWidget {
  final IconData icon;
  final String? text;
  final String placeholder;
  final VoidCallback onTap;

  const _FieldButton(
      {required this.icon, required this.text, required this.placeholder, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = Surfaces.of(context);
    return Material(
      color: theme.inputDecorationTheme.fillColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: surfaces.hairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(children: [
            Icon(icon, size: 17, color: surfaces.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text ?? placeholder,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13, color: text == null ? surfaces.muted : null)),
            ),
            Icon(Icons.unfold_more, size: 16, color: surfaces.muted),
          ]),
        ),
      ),
    );
  }
}

class _SuggestChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Gibt es noch nicht – wird beim Klick angelegt.
  final bool isNew;
  const _SuggestChip(
      {required this.icon, required this.label, required this.onTap, this.isNew = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: StadiumBorder(side: BorderSide(color: scheme.accentText.withValues(alpha: 0.4))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: scheme.accentText),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: scheme.accentText)),
            ),
            if (isNew) ...[
              const SizedBox(width: 4),
              Text(context.s.newBadge,
                  style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: scheme.tertiary)),
            ],
          ]),
        ),
      ),
    );
  }
}

class _CustomFieldInput extends StatefulWidget {
  final CustomField field;
  final dynamic value;
  final ValueChanged<dynamic> onChanged;
  final VoidCallback onRemove;

  const _CustomFieldInput({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_CustomFieldInput> createState() => _CustomFieldInputState();
}

class _CustomFieldInputState extends State<_CustomFieldInput> {
  late final _ctrl = TextEditingController(text: widget.value?.toString() ?? '');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final f = widget.field;
    final surfaces = Surfaces.of(context);
    Widget input;
    switch (f.dataType) {
      case 'boolean':
        input = Align(
          alignment: Alignment.centerLeft,
          child: Switch(
            value: widget.value == true,
            onChanged: (v) => widget.onChanged(v),
          ),
        );
      case 'date':
        final d = widget.value is String ? DateTime.tryParse(widget.value) : null;
        input = _FieldButton(
          icon: Icons.event_outlined,
          text: d == null ? null : formatDate(context, d),
          placeholder: s.none,
          onTap: () async {
            final r = await showDatePicker(
                context: context,
                initialDate: d ?? DateTime.now(),
                firstDate: DateTime(1900),
                lastDate: DateTime(2100));
            if (r != null) widget.onChanged(formatApiDate(r));
          },
        );
      case 'select':
        input = DropdownButtonFormField<String>(
          initialValue: f.options.any((o) => '${o.id}' == '${widget.value}')
              ? '${widget.value}'
              : null,
          isExpanded: true,
          items: [
            for (final o in f.options)
              DropdownMenuItem(value: '${o.id}', child: Text(o.label)),
          ],
          onChanged: (v) {
            final o = f.options.firstWhereOrNull((o) => '${o.id}' == v);
            widget.onChanged(o?.id);
          },
        );
      case 'documentlink':
        final ids = (widget.value as List?)?.join(', ') ?? '–';
        input = Text(ids, style: TextStyle(color: surfaces.muted, fontSize: 13));
      case 'integer':
        input = TextField(
          controller: _ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))],
          style: const TextStyle(fontSize: 13),
          onChanged: (v) => widget.onChanged(v.isEmpty ? null : int.tryParse(v)),
        );
      case 'float':
        input = TextField(
          controller: _ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(fontSize: 13),
          onChanged: (v) =>
              widget.onChanged(v.isEmpty ? null : double.tryParse(v.replaceAll(',', '.'))),
        );
      default: // string, url, monetary, longtext
        input = TextField(
          controller: _ctrl,
          maxLines: f.dataType == 'longtext' ? 4 : 1,
          minLines: 1,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
              hintText: f.dataType == 'monetary' ? 'EUR12.50' : null),
          onChanged: (v) => widget.onChanged(v.isEmpty ? null : v),
        );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: _Label(f.name)),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: InkWell(
            onTap: widget.onRemove,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.close, size: 14, color: surfaces.muted),
            ),
          ),
        ),
      ]),
      input,
    ]);
  }
}

class _Info extends StatelessWidget {
  final Document doc;
  const _Info({required this.doc});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 110,
                child: Text(k, style: TextStyle(fontSize: 12, color: surfaces.muted))),
            Expanded(child: SelectableText(v, style: const TextStyle(fontSize: 12))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        row(s.added, formatDateTime(context, doc.added)),
        row(s.modified, formatDateTime(context, doc.modified)),
        if (doc.originalFileName != null) row(s.originalFile, doc.originalFileName!),
        if (doc.pageCount != null) row(s.pages, '${doc.pageCount}'),
        if (doc.mimeType != null) row(s.fileType, doc.mimeType!),
        row('ID', '${doc.id}'),
      ]),
    );
  }
}
