import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/paperless_client.dart';
import '../../core/platform/desktop.dart';
import '../../core/state/metadata.dart';
import '../../core/state/upload_queue.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/pickers.dart';
import '../../shared/widgets.dart';

/// Dateien auswählen und – mit optionalen Angaben – hochladen.
Future<void> pickAndUpload(BuildContext context, WidgetRef ref) async {
  final r = await FilePicker.pickFiles(dialogTitle: context.s.uploadFiles);
  final paths = r.map((f) => f.path).whereType<String>().toList();
  if (paths.isEmpty || !context.mounted) return;
  await showUploadDialog(context, ref, paths);
}

/// Dateien sofort hochladen (Ablegen, Dock, Kontextmenü).
void quickUpload(BuildContext context, WidgetRef ref, List<String> paths) {
  final n = ref.read(uploadQueueProvider.notifier).add(paths);
  if (n > 0 && context.mounted) showMessage(context, context.s.uploadingN(n));
}

Future<void> showUploadDialog(
    BuildContext context, WidgetRef ref, List<String> paths) async {
  final meta = await showDialog<UploadMeta>(
    context: context,
    builder: (_) => _UploadDialog(paths: paths),
  );
  if (meta == null || !context.mounted) return;
  final n = ref.read(uploadQueueProvider.notifier).add(paths, meta);
  if (n > 0) showMessage(context, context.s.uploadingN(n));
}

class _UploadDialog extends ConsumerStatefulWidget {
  final List<String> paths;
  const _UploadDialog({required this.paths});

  @override
  ConsumerState<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends ConsumerState<_UploadDialog> {
  final _title = TextEditingController();
  DateTime? _created;
  int? _correspondent;
  int? _documentType;
  int? _storagePath;
  final List<int> _tags = [];

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final meta = ref.watch(metaProvider);
    final surfaces = Surfaces.of(context);
    final single = widget.paths.length == 1;
    final names = widget.paths.map((p) => p.split(RegExp(r'[\\/]')).last).toList();

    Widget row(String label, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(
                width: 130,
                child: Text(label, style: TextStyle(fontSize: 13, color: surfaces.muted))),
            Expanded(child: child),
          ]),
        );

    Widget pickBtn(String? text, VoidCallback onTap) => OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
          child: Text(text ?? s.automatic,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: text == null ? surfaces.muted : null)),
        );

    Future<void> pick(NamedKind kind, int? cur, void Function(int?) set) async {
      final r = await pickNamed(context, ref, kind, cur);
      if (r != null) setState(() => set(r.id));
    }

    return AlertDialog(
      title: Text(s.uploadDocuments(widget.paths.length)),
      content: SizedBox(
        width: 480,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            constraints: const BoxConstraints(maxHeight: 110),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: surfaces.sidebar,
              borderRadius: BorderRadius.circular(8),
            ),
            child: ListView(shrinkWrap: true, children: [
              for (final n in names)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Icon(Icons.insert_drive_file_outlined, size: 15, color: surfaces.muted),
                    const SizedBox(width: 6),
                    Expanded(child: Text(n, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          Text(s.uploadMetaHint, style: TextStyle(fontSize: 12, color: surfaces.muted)),
          const SizedBox(height: 12),
          if (single)
            row(s.title, TextField(
              controller: _title,
              decoration: InputDecoration(hintText: s.automatic),
            )),
          row(s.dateCreated, pickBtn(_created == null ? null : formatDate(context, _created), () async {
            final d = await showDatePicker(
                context: context,
                initialDate: _created ?? DateTime.now(),
                firstDate: DateTime(1900),
                lastDate: DateTime(2100));
            if (d != null) setState(() => _created = d);
          })),
          row(s.correspondent, pickBtn(namedLabel(meta, NamedKind.correspondent, _correspondent),
              () => pick(NamedKind.correspondent, _correspondent, (v) => _correspondent = v))),
          row(s.documentType, pickBtn(namedLabel(meta, NamedKind.documentType, _documentType),
              () => pick(NamedKind.documentType, _documentType, (v) => _documentType = v))),
          row(s.storagePath, pickBtn(namedLabel(meta, NamedKind.storagePath, _storagePath),
              () => pick(NamedKind.storagePath, _storagePath, (v) => _storagePath = v))),
          row(s.tags, Wrap(spacing: 5, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final id in _tags)
              if (meta.tags[id] != null)
                TagChip(meta.tags[id]!, onDeleted: () => setState(() => _tags.remove(id))),
            TextButton.icon(
              onPressed: () async {
                final r = await pickTags(context, ref, _tags.toSet());
                if (r != null) {
                  setState(() => _tags
                    ..clear()
                    ..addAll(r));
                }
              },
              icon: const Icon(Icons.add, size: 16),
              label: Text(s.addTag),
            ),
          ])),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton.icon(
          autofocus: true,
          onPressed: () => Navigator.pop(
            context,
            UploadMeta(
              title: single ? _title.text.trim() : null,
              created: _created,
              correspondent: _correspondent,
              documentType: _documentType,
              storagePath: _storagePath,
              tags: List.of(_tags),
            ),
          ),
          icon: const Icon(Icons.upload, size: 18),
          label: Text(s.upload),
        ),
      ],
    );
  }
}

/// Über den Scanner des Systems scannen und das Ergebnis hochladen.
Future<void> scanAndUpload(BuildContext context, WidgetRef ref) async {
  final s = context.s;
  try {
    final paths = await scanDocuments(s.scanTitle);
    if (!context.mounted) return;
    if (paths.isEmpty) {
      showMessage(context, s.scanCancelled);
      return;
    }
    await showUploadDialog(context, ref, paths);
  } catch (e) {
    if (context.mounted) showMessage(context, '${s.scanFailed}: $e');
  }
}
