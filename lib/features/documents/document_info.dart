import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/api/paperless_client.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import 'document_actions.dart';

/// Inspektor-Tab „Info“: Versionen, technische Angaben, Änderungsverlauf.
class DocumentInfoTab extends ConsumerWidget {
  final Document doc;
  const DocumentInfoTab({super.key, required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
      if (doc.versions.isNotEmpty) ...[
        SectionLabel(s.versions),
        _Versions(doc: doc),
      ],
      SectionLabel(s.technical),
      _Technical(doc: doc),
      SectionLabel(s.history),
      _History(doc: doc),
    ]);
  }
}

class _Box extends StatelessWidget {
  final Widget child;
  const _Box({required this.child});
  @override
  Widget build(BuildContext context) {
    final surfaces = Surfaces.of(context);
    return Material(
      color: surfaces.list,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: BorderSide(color: surfaces.hairline),
      ),
      child: Padding(padding: const EdgeInsets.all(10), child: child),
    );
  }
}

// ---------------------------------------------------------------------------

class _Versions extends ConsumerWidget {
  final Document doc;
  const _Versions({required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final shown = ref.watch(previewVersionProvider(doc.id));
    final versions = doc.versions;
    final actions = DocumentActions(context, ref);
    // Nummerierung: älteste = 1.
    String label(DocVersion v) =>
        v.label ?? (v.isRoot ? s.originalVersion : s.versionN(versions.length - versions.indexOf(v)));

    return _Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final v in versions)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Icon(
                v == versions.first ? Icons.radio_button_checked : Icons.history,
                size: 16,
                color: v == versions.first ? scheme.accentText : surfaces.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                      child: Text(label(v),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: shown == v.id || (shown == null && v == versions.first)
                                  ? FontWeight.w700
                                  : FontWeight.w500)),
                    ),
                    if (v == versions.first) ...[
                      const SizedBox(width: 6),
                      Text(s.currentVersion,
                          style: TextStyle(fontSize: 11, color: scheme.accentText, fontWeight: FontWeight.w600)),
                    ],
                  ]),
                  Text(formatDateTime(context, v.added),
                      style: TextStyle(fontSize: 11, color: surfaces.muted)),
                ]),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz, size: 17, color: surfaces.muted),
                tooltip: s.more,
                onSelected: (a) async {
                  switch (a) {
                    case 'show':
                      ref.read(previewVersionProvider(doc.id).notifier)
                          .set(v == versions.first ? null : v.id);
                    case 'label':
                      await _rename(context, ref, v);
                    case 'delete':
                      await _delete(context, ref, v);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'show', child: Text(s.showVersion)),
                  PopupMenuItem(value: 'label', child: Text(s.renameVersion)),
                  if (!v.isRoot) PopupMenuItem(value: 'delete', child: Text(s.delete)),
                ],
              ),
            ]),
          ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => actions.uploadVersion(doc),
          icon: const Icon(Icons.upload_file_outlined, size: 17),
          label: Text(s.uploadVersion),
        ),
      ]),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, DocVersion v) async {
    final s = context.s;
    final ctrl = TextEditingController(text: v.label ?? '');
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.renameVersion.replaceAll(' …', '')),
        content: SizedBox(
          width: 340,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 64,
            decoration: InputDecoration(labelText: s.versionLabel),
            onSubmitted: (t) => Navigator.pop(c, t),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: Text(s.save)),
        ],
      ),
    );
    if (r == null) return;
    try {
      await ref.read(clientProvider).setVersionLabel(doc.id, v.id, r.trim().isEmpty ? null : r.trim());
      ref.invalidate(documentProvider(doc.id));
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, DocVersion v) async {
    final s = context.s;
    final ok = await confirm(context,
        title: s.deleteVersion, message: s.deleteForeverMessage, action: s.delete, destructive: true);
    if (!ok) return;
    try {
      await ref.read(clientProvider).deleteVersion(doc.id, v.id);
      if (ref.read(previewVersionProvider(doc.id)) == v.id) {
        ref.read(previewVersionProvider(doc.id).notifier).set(null);
      }
      ref.invalidate(documentProvider(doc.id));
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }
}

// ---------------------------------------------------------------------------

String formatBytes(int? b) {
  if (b == null) return '–';
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
}

class _Technical extends ConsumerWidget {
  final Document doc;
  const _Technical({required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final meta = ref.watch(docMetadataProvider(doc.id));
    Widget row(String k, String? v, {bool copy = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 122,
                child: Text(k, style: TextStyle(fontSize: 12, color: surfaces.muted))),
            Expanded(
              child: SelectableText(v == null || v.isEmpty ? '–' : v,
                  style: TextStyle(fontSize: 12, fontFamily: copy ? 'monospace' : null)),
            ),
          ]),
        );
    return _Box(
      child: meta.when(
        loading: () => const Padding(
            padding: EdgeInsets.all(8),
            child: Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))),
        error: (e, _) => Text(errorText(s, e), style: const TextStyle(fontSize: 12)),
        data: (m) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          row(s.originalFile, doc.originalFileName),
          row(s.fileName, m.mediaFilename),
          row(s.fileType, m.originalMimeType),
          row(s.fileSize, formatBytes(m.originalSize)),
          row(s.checksum, m.originalChecksum, copy: true),
          row(s.archivePdf, m.hasArchiveVersion ? '${s.yes} · ${formatBytes(m.archiveSize)}' : s.no),
          if (m.lang != null) row(s.language, m.lang),
          if (m.originalMetadata.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                dense: true,
                title: Text(s.embeddedMetadata, style: const TextStyle(fontSize: 12.5)),
                children: [for (final e in m.originalMetadata) row(e.key, e.value)],
              ),
            ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _History extends ConsumerWidget {
  final Document doc;
  const _History({required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final history = ref.watch(historyProvider(doc.id));
    final meta = ref.watch(metaProvider);

    return _Box(
      child: history.when(
        loading: () => const Padding(
            padding: EdgeInsets.all(8),
            child: Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))),
        error: (e, _) {
          final ex = ApiException.from(e);
          final text = ex.kind == ApiErrorKind.forbidden
              ? s.historyForbidden
              : (ex.detail.contains('Audit log') || ex.statusCode == 400)
                  ? s.historyDisabled
                  : errorText(s, e);
          return Text(text, style: TextStyle(fontSize: 12, color: surfaces.muted));
        },
        data: (list) {
          if (list.isEmpty) {
            return Text(s.noHistory, style: TextStyle(fontSize: 12, color: surfaces.muted));
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final h in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(
                      switch (h.action) {
                        'create' => Icons.add_circle_outline,
                        'delete' => Icons.remove_circle_outline,
                        _ => Icons.edit_outlined,
                      },
                      size: 15,
                      color: scheme.accentText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${switch (h.action) {
                          'create' => s.actionCreate,
                          'delete' => s.actionDelete,
                          _ => s.actionUpdate,
                        }} · ${h.actor ?? s.system} · ${formatDateTime(context, h.timestamp)}',
                        style: TextStyle(fontSize: 11, color: surfaces.muted),
                      ),
                      for (final c in h.changes.entries.take(8))
                        Text(_change(s, meta, c.key, c.value),
                            style: const TextStyle(fontSize: 12), maxLines: 3, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

/// Eine Änderung lesbar machen. Paperless liefert Felder als [alt, neu]
/// und Beziehungen (Tags) als {type, operation, objects}.
String _change(S s, Metadata meta, String field, dynamic v) {
  final name = switch (field) {
    'title' => s.title,
    'created' => s.dateCreated,
    'correspondent' => s.correspondent,
    'document_type' => s.documentType,
    'storage_path' => s.storagePath,
    'tags' => s.tags,
    'archive_serial_number' => s.asn,
    'content' => s.content,
    'owner' => s.owner,
    'notes' => s.notes,
    'custom_fields' => s.customFields,
    _ => field,
  };
  String val(dynamic x) {
    if (x == null || x == 'None' || '$x'.isEmpty) return '–';
    final id = int.tryParse('$x');
    if (id != null) {
      final n = switch (field) {
        'correspondent' => meta.correspondents[id]?.name,
        'document_type' => meta.documentTypes[id]?.name,
        'storage_path' => meta.storagePaths[id]?.name,
        _ => null,
      };
      if (n != null) return n;
    }
    final t = '$x';
    return t.length > 60 ? '${t.substring(0, 60)} …' : t;
  }

  if (v is List && v.length == 2) {
    if (field == 'content') return '$name ✎';
    return '$name: ${val(v[0])} → ${val(v[1])}';
  }
  if (v is Map) {
    final op = v['operation'] == 'delete' ? '−' : '+';
    final objs = (v['objects'] as List?)?.join(', ') ?? '';
    return '$name: $op $objs';
  }
  return '$name: ${val(v)}';
}
