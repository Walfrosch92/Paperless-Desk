import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/metadata.dart';
import '../../core/state/session.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import 'page_editor.dart';

/// Aktionen auf Dokumenten – gemeinsam für Detailansicht, Mehrfachauswahl
/// und Tastaturkürzel.
/// Welche Tags/Korrespondenten … die ausgewählten Dokumente schon haben.
final selectionDataProvider = FutureProvider.autoDispose.family<Map<String, Map<int, int>>, String>(
  (ref, key) => ref
      .watch(clientProvider)
      .selectionData([for (final p in key.split(',')) int.parse(p)]),
);

class DocumentActions {
  final BuildContext context;
  final WidgetRef ref;
  DocumentActions(this.context, this.ref);

  S get s => context.s;

  /// Passt das Dokument nach einer Änderung noch in die aktuelle Ansicht?
  /// (Genau prüfbar nur für den Posteingang – sonst bleibt es stehen, bis
  /// neu geladen wird.)
  bool _stillMatches(Document d) {
    final item = ref.read(sidebarProvider);
    if (item is InboxItem) {
      final inbox = ref.read(metaProvider).inboxTagIds;
      return d.tags.any(inbox.contains);
    }
    return true;
  }

  void applyUpdated(Document d) {
    final matches = _stillMatches(d);
    if (!matches) ref.read(selectionProvider.notifier).selectAfterRemoval({d.id});
    ref.read(documentListProvider.notifier).replace(d, stillMatches: matches);
    ref.invalidate(documentProvider(d.id));
    ref.invalidate(inboxCountProvider);
  }

  /// Posteingang erledigt: alle Posteingangs-Tags entfernen.
  Future<void> markDone(List<int> ids) async {
    final inbox = ref.read(metaProvider).inboxTagIds;
    if (inbox.isEmpty || ids.isEmpty) return;
    try {
      final client = ref.read(clientProvider);
      if (ids.length == 1) {
        final doc = await client.document(ids.first);
        final updated = await client.updateDocument(doc.id,
            {'tags': doc.tags.where((t) => !inbox.contains(t)).toList()});
        applyUpdated(updated);
      } else {
        await client.bulkEdit(ids, 'modify_tags',
            {'add_tags': <int>[], 'remove_tags': inbox});
        _afterBulk(ids.toSet(), removedFromView: ref.read(sidebarProvider) is InboxItem);
      }
      if (context.mounted) showMessage(context, s.markedDone(ids.length));
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  Future<void> delete(List<int> ids) async {
    if (ids.isEmpty) return;
    final ok = await confirm(context,
        title: s.deleteTitle(ids.length),
        message: s.deleteMessage,
        action: s.delete,
        destructive: true);
    if (!ok) return;
    try {
      final client = ref.read(clientProvider);
      if (ids.length == 1) {
        await client.deleteDocument(ids.first);
      } else {
        await client.documentOperation('delete', ids, {});
      }
      _afterBulk(ids.toSet(), removedFromView: true);
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  /// Nach Massenbearbeitung: Liste neu laden bzw. Einträge entfernen.
  void _afterBulk(Set<int> ids, {bool removedFromView = false}) {
    if (removedFromView) {
      ref.read(selectionProvider.notifier).selectAfterRemoval(ids);
      ref.read(documentListProvider.notifier).remove(ids);
    } else {
      ref.invalidate(documentListProvider);
    }
    for (final id in ids) {
      ref.invalidate(documentProvider(id));
    }
    ref.invalidate(inboxCountProvider);
    ref.invalidate(metadataProvider); // Zähler in der Seitenleiste
    ref.invalidate(trashProvider);
  }

  Future<void> bulk(List<int> ids, String method, Map<String, dynamic> params) async {
    try {
      await ref.read(clientProvider).bulkEdit(ids, method, params);
      _afterBulk(ids.toSet());
      ref.invalidate(selectionDataProvider);
      if (context.mounted) showMessage(context, s.bulkDone(ids.length));
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  Future<void> openInBrowser(int id) =>
      launchUrl(Uri.parse(ref.read(clientProvider).webUrl(id)));

  String _fileName(Document d, {required bool original}) {
    final orig = d.originalFileName ?? 'document-${d.id}.pdf';
    if (original) return orig;
    final base = (d.title.isEmpty ? 'document-${d.id}' : d.title)
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return d.archivedFileName != null ? '$base.pdf' : orig;
  }

  /// Speichern unter … (erst in einen temporären Ordner laden, dann den
  /// Speichern-Dialog des Systems zeigen).
  Future<void> saveAs(Document d, {bool original = false}) async {
    try {
      final dir = await Directory.systemTemp.createTemp('paperless-desk');
      final name = _fileName(d, original: original);
      final tmp = File('${dir.path}${Platform.pathSeparator}$name');
      await ref.read(clientProvider).download(d.id, tmp.path, original: original);
      final Uri? target;
      if (FilePicker.supportsSaveFileFromStream) {
        target = await FilePicker.saveFileFromStream(
            fileName: name, dialogTitle: s.saveAs,
            data: tmp.openRead().map(Uint8List.fromList));
      } else {
        target = await FilePicker.saveFile(
            fileName: name, dialogTitle: s.saveAs, bytes: await tmp.readAsBytes());
      }
      await dir.delete(recursive: true);
      if (target != null && context.mounted) showMessage(context, s.saved);
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  /// Mit dem Standardprogramm öffnen (Vorschau, Acrobat …).
  Future<void> openWithSystem(Document d) async {
    try {
      final dir = await Directory.systemTemp.createTemp('paperless-desk');
      final path = '${dir.path}${Platform.pathSeparator}${_fileName(d, original: false)}';
      await ref.read(clientProvider).download(d.id, path);
      await launchUrl(Uri.file(path));
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  // -------------------------------------------------------------------------
  // Werkzeuge: laufen als Aufgabe auf dem Server
  // -------------------------------------------------------------------------

  /// Startet eine Dokument-Operation, wartet auf die Aufgabe und lädt danach
  /// neu. Läuft weiter, auch wenn die Ansicht inzwischen gewechselt wurde.
  Future<void> runOperation(String op, List<int> ids, Map<String, dynamic> params,
      {bool removesFromView = false}) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final scheme = Theme.of(context).colorScheme;
    final texts = s;
    void notify(String text, {bool error = false}) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(text),
          backgroundColor: error ? scheme.error : null,
          duration: Duration(seconds: error ? 6 : 3)));
    try {
      final client = container.read(clientProvider);
      final taskId = await client.documentOperation(op, ids, params);
      notify(texts.processingStarted);
      final ok = await _waitForTask(container, taskId);
      refreshAfterOperation(container, ids.toSet(), removed: removesFromView);
      notify(ok ? texts.processingDone : texts.processingFailed, error: !ok);
    } catch (e) {
      notify(errorText(texts, e), error: true);
    }
  }

  static Future<bool> _waitForTask(ProviderContainer c, String? taskId) async {
    if (taskId == null || taskId.isEmpty) {
      await Future<void>.delayed(const Duration(seconds: 3));
      return true;
    }
    for (var i = 0; i < 120; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      try {
        final t = await c.read(clientProvider).task(taskId);
        if (t?.state == TaskState.success) return true;
        if (t?.state == TaskState.failure) return false;
      } catch (_) {}
    }
    return true;
  }

  static void refreshAfterOperation(ProviderContainer c, Set<int> ids, {bool removed = false}) {
    // Vorschaubilder haben sich geändert (gedreht, Seiten entfernt …).
    PaintingBinding.instance.imageCache.clear();
    if (removed) {
      c.read(selectionProvider.notifier).selectAfterRemoval(ids);
    }
    c.invalidate(documentListProvider);
    for (final id in ids) {
      c.invalidate(documentProvider(id));
      c.invalidate(historyProvider(id));
      c.invalidate(docMetadataProvider(id));
    }
    c.invalidate(inboxCountProvider);
    c.invalidate(metadataProvider);
    c.invalidate(trashProvider);
  }

  Future<void> rotate(List<int> ids, int degrees) =>
      runOperation('rotate', ids, {'degrees': degrees});

  Future<void> reprocess(List<int> ids) async {
    final ok = await confirm(context,
        title: s.reprocess, message: s.reprocessMessage, action: s.reprocess);
    if (ok) await runOperation('reprocess', ids, {});
  }

  Future<void> removePassword(Document d) async {
    final ctrl = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.removePassword.replaceAll(' …', '')),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            obscureText: true,
            decoration: InputDecoration(labelText: s.passwordPdfHint),
            onSubmitted: (v) => Navigator.pop(c, v),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: Text(s.apply)),
        ],
      ),
    );
    if (pw == null || pw.isEmpty) return;
    await runOperation('remove_password', [d.id],
        {'password': pw, 'update_document': true, 'include_metadata': true});
  }

  Future<void> editPages(Document d) async {
    final r = await showPageEditor(context, ref, d);
    if (r == null) return;
    await runOperation('edit_pdf', [d.id], {
      'operations': r.operations,
      'update_document': r.updateDocument,
      'delete_original': r.deleteOriginal,
      'include_metadata': true,
    }, removesFromView: r.deleteOriginal);
  }

  Future<void> merge(List<Document> docs) async {
    final r = await showMergeDialog(context, docs);
    if (r == null) return;
    await runOperation('merge', r.order, {
      'metadata_document_id': r.metadataFrom,
      'delete_originals': r.deleteOriginals,
    }, removesFromView: r.deleteOriginals);
  }

  /// Mehrere Dokumente als ZIP speichern.
  Future<void> downloadZip(List<int> ids, String content) async {
    try {
      showMessage(context, s.processingStarted);
      final bytes = await ref.read(clientProvider).bulkDownload(ids, content: content);
      final target = await FilePicker.saveFile(
          fileName: 'documents.zip', dialogTitle: s.saveAs, bytes: bytes);
      if (target != null && context.mounted) showMessage(context, s.saved);
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  /// Neue Version hochladen (Paperless ≥ 3.0).
  Future<void> uploadVersion(Document d) async {
    final files = await FilePicker.pickFiles(dialogTitle: s.uploadVersion.replaceAll(' …', ''));
    final path = files.firstOrNull?.path;
    if (path == null || !context.mounted) return;
    final label = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.uploadVersion.replaceAll(' …', '')),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(File(path).uri.pathSegments.last, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            TextField(
              controller: label,
              autofocus: true,
              maxLength: 64,
              decoration: InputDecoration(labelText: s.versionLabel),
              onSubmitted: (_) => Navigator.pop(c, true),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(s.upload)),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final texts = s;
    try {
      final task = await container.read(clientProvider).uploadVersion(d.id, File(path), label: label.text);
      messenger.showSnackBar(SnackBar(content: Text(texts.versionUploaded)));
      final ok = await _waitForTask(container, task);
      refreshAfterOperation(container, {d.id});
      messenger.showSnackBar(SnackBar(content: Text(ok ? texts.processingDone : texts.processingFailed)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(texts, e))));
    }
  }
}
