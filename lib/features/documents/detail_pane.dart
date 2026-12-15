import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/desktop.dart';
import '../../l10n/strings_more.dart';
import '../../core/state/offline.dart';
import 'unsaved_changes.dart';
import 'package:pdfrx/pdfrx.dart';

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
import '../chat/chat_panel.dart';
import 'document_actions.dart';
import 'document_info.dart';
import 'filter_bar.dart';
import 'metadata_editor.dart';
import 'sharing.dart';

/// Rechte Seite: nichts gewählt → Hinweis, ein Dokument → Vorschau +
/// Inspektor, mehrere → Massenbearbeitung.
class DetailPane extends ConsumerWidget {
  /// Bei schmalem Fenster: Zurück zur Liste.
  final VoidCallback? onBack;
  const DetailPane({super.key, this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final sel = ref.watch(selectionProvider);
    final surfaces = Surfaces.of(context);
    Widget body;
    if (sel.ids.isEmpty) {
      body = Column(
        children: [
          SizedBox(height: kTitlebarInset),
          Expanded(
            child: EmptyState(
              icon: Icons.description_outlined,
              title: s.nothingSelected,
              message: s.nothingSelectedSub,
            ),
          ),
        ],
      );
    } else if (sel.ids.length > 1) {
      body = BulkPanel(ids: sel.ids.toList());
    } else {
      body = DocumentDetail(
        key: ValueKey(sel.single),
        id: sel.single!,
        onBack: onBack,
      );
    }
    return ColoredBox(color: surfaces.canvas, child: body);
  }
}

class DocumentDetail extends ConsumerWidget {
  final int id;
  final VoidCallback? onBack;
  const DocumentDetail({super.key, required this.id, this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(documentProvider(id));
    // Solange das volle Dokument lädt: Eintrag aus der Liste zeigen.
    final fromList = ref
        .watch(documentListProvider)
        .value
        ?.items
        .where((d) => d.id == id)
        .firstOrNull;
    final doc = async.value ?? fromList;
    if (doc == null) {
      return async.hasError
          ? EmptyState(
              icon: Icons.error_outline,
              title: s.loadFailed,
              message: errorText(s, async.error!),
              action: OutlinedButton(
                onPressed: () => ref.invalidate(documentProvider(id)),
                child: Text(s.retry),
              ),
            )
          : const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    final layout = ref.watch(layoutProvider);
    final surfaces = Surfaces.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DetailHeader(doc: doc, onBack: onBack),
        Divider(height: 1, color: surfaces.hairline),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _RememberOffline(doc: doc, child: DocumentPreview(doc: doc))),
              if (layout.inspector) ...[
                VerticalDivider(width: 1, color: surfaces.hairline),
                SizedBox(
                  width: kInspectorWidth,
                  child: ColoredBox(
                    color: surfaces.inspector,
                    // Bis das volle Dokument da ist, nicht bearbeiten (sonst
                    // fehlen Inhalt/benutzerdefinierte Felder).
                    child: async.value == null
                        ? const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _Inspector(doc: async.value!),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailHeader extends ConsumerWidget {
  final Document doc;
  final VoidCallback? onBack;
  const _DetailHeader({required this.doc, this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final meta = ref.watch(metaProvider);
    final layout = ref.watch(layoutProvider);
    final surfaces = Surfaces.of(context);
    final t = Theme.of(context).textTheme;
    final actions = DocumentActions(context, ref);
    final inInbox = doc.tags.any(meta.inboxTagIds.contains);
    final corr = namedLabel(meta, NamedKind.correspondent, doc.correspondent);
    final type = namedLabel(meta, NamedKind.documentType, doc.documentType);
    final sub = [?corr, ?type, formatDate(context, doc.created)].join(' · ');

    return Container(
      color: surfaces.inspector,
      padding: EdgeInsets.fromLTRB(
        onBack != null ? 6 : 18,
        kTitlebarInset + 8,
        10,
        10,
      ),
      child: Row(
        children: [
          if (onBack != null)
            ToolButton(
              icon: Icons.arrow_back,
              tooltip: s.back,
              onPressed: onBack,
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.title.isEmpty ? '#${doc.id}' : doc.title,
                  style: t.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: t.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (inInbox) ...[
            Tooltip(
              message: s.doneTooltip,
              child: FilledButton.tonalIcon(
                onPressed: () => actions.markDone([doc.id]),
                icon: const Icon(Icons.inbox_outlined, size: 17),
                label: Text(s.doneShort),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          ToolButton(
            icon: Icons.open_in_new,
            tooltip: s.openWithSystem,
            onPressed: () => actions.openWithSystem(doc),
          ),
          MenuAnchor(
            builder: (_, c, _) => ToolButton(
              icon: Icons.download_outlined,
              tooltip: s.download,
              onPressed: () => c.isOpen ? c.close() : c.open(),
            ),
            menuChildren: [
              MenuItemButton(
                leadingIcon: const Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 17,
                ),
                onPressed: () => actions.saveAs(doc),
                child: Text(s.downloadArchived),
              ),
              MenuItemButton(
                leadingIcon: const Icon(
                  Icons.insert_drive_file_outlined,
                  size: 17,
                ),
                onPressed: () => actions.saveAs(doc, original: true),
                child: Text(s.downloadOriginal),
              ),
            ],
          ),
          MenuAnchor(
            builder: (_, c, _) => ToolButton(
              icon: Icons.more_horiz,
              tooltip: s.more,
              onPressed: () => c.isOpen ? c.close() : c.open(),
            ),
            menuChildren: [
              MenuItemButton(
                leadingIcon: const Icon(Icons.open_in_new, size: 17),
                onPressed: () => openDocumentWindow(doc.id, doc.title),
                child: Text(s.openInWindow),
              ),
              if (doc.isPdfPreview || doc.isImage)
                MenuItemButton(
                  leadingIcon: const Icon(Icons.print_outlined, size: 17),
                  onPressed: () => printDocument(context, ref, doc),
                  child: Text(s.print),
                ),
              if (offlineSupported(doc))
                MenuItemButton(
                  leadingIcon: Icon(
                      (ref.watch(offlineDocProvider(doc.id)).value?.pinned ?? false)
                          ? Icons.offline_pin
                          : Icons.offline_pin_outlined,
                      size: 17),
                  onPressed: () {
                    final pinned = ref.read(offlineDocProvider(doc.id)).value?.pinned ?? false;
                    ref.read(offlineSaverProvider).save(doc, pin: !pinned).then((_) {
                      if (context.mounted) {
                        showMessage(context, pinned ? s.offlineUnpinned : s.offlinePinned);
                      }
                    }, onError: (e) {
                      if (context.mounted) showMessage(context, errorText(s, e), error: true);
                    });
                  },
                  child: Text(s.keepOffline),
                ),
              const Divider(),
              MenuItemButton(
                leadingIcon: const Icon(Icons.public, size: 17),
                onPressed: () => actions.openInBrowser(doc.id),
                child: Text(s.openInBrowser),
              ),
              MenuItemButton(
                leadingIcon: const Icon(Icons.join_inner, size: 17),
                onPressed: () => showSimilar(ref, doc.id),
                child: Text(s.similarDocuments),
              ),
              const Divider(),
              MenuItemButton(
                leadingIcon: const Icon(Icons.link, size: 17),
                onPressed: () => showShareLinks(context, doc),
                child: Text(s.shareLinks),
              ),
              MenuItemButton(
                leadingIcon: const Icon(Icons.mail_outline, size: 17),
                onPressed: () => showEmailDialog(context, [doc]),
                child: Text(s.sendEmail),
              ),
              MenuItemButton(
                leadingIcon: const Icon(Icons.lock_person_outlined, size: 17),
                onPressed: () => showPermissionsDialog(context, [doc.id]),
                child: Text(s.permissions),
              ),
              const Divider(),
              if (doc.isPdfPreview) ...[
                MenuItemButton(
                  leadingIcon: const Icon(Icons.rotate_left, size: 17),
                  onPressed: () => actions.rotate([doc.id], 270),
                  child: Text(s.rotateLeft),
                ),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.rotate_right, size: 17),
                  onPressed: () => actions.rotate([doc.id], 90),
                  child: Text(s.rotateRight),
                ),
                MenuItemButton(
                  leadingIcon: const Icon(
                    Icons.auto_stories_outlined,
                    size: 17,
                  ),
                  onPressed: () => actions.editPages(doc),
                  child: Text(s.editPages),
                ),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.lock_open_outlined, size: 17),
                  onPressed: () => actions.removePassword(doc),
                  child: Text(s.removePassword),
                ),
              ],
              MenuItemButton(
                leadingIcon: const Icon(
                  Icons.document_scanner_outlined,
                  size: 17,
                ),
                onPressed: () => actions.reprocess([doc.id]),
                child: Text(s.reprocess),
              ),
              if (doc.versions.isNotEmpty)
                MenuItemButton(
                  leadingIcon: const Icon(Icons.upload_file_outlined, size: 17),
                  onPressed: () => actions.uploadVersion(doc),
                  child: Text(s.uploadVersion),
                ),
              const Divider(),
              MenuItemButton(
                leadingIcon: const Icon(Icons.refresh, size: 17),
                onPressed: () {
                  ref.invalidate(documentProvider(doc.id));
                  ref.invalidate(suggestionsProvider(doc.id));
                  ref.invalidate(notesProvider(doc.id));
                },
                child: Text(s.reload),
              ),
              const Divider(),
              MenuItemButton(
                leadingIcon: Icon(
                  Icons.delete_outline,
                  size: 17,
                  color: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => actions.delete([doc.id]),
                child: Text(
                  s.delete,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ),
          const SizedBox(width: 2),
          ToolButton(
            icon: Icons.view_sidebar_outlined,
            tooltip: s.inspector,
            active: layout.inspector,
            onPressed: () =>
                ref.read(layoutProvider.notifier).toggleInspector(),
          ),
        ],
      ),
    );
  }
}

/// Vorschau eines Dokuments (PDF, Bild oder Text) – auch im eigenen Fenster.
class DocumentPreview extends ConsumerWidget {
  final Document doc;
  const DocumentPreview({super.key, required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(clientProvider);
    final surfaces = Surfaces.of(context);
    final version = ref.watch(previewVersionProvider(doc.id));
    final url = client.previewUrl(doc.id, version: version);
    final key = ValueKey(
      '${doc.id}-${doc.modified?.millisecondsSinceEpoch}-$version',
    );

    if (version != null) {
      final v = doc.versions.where((x) => x.id == version).firstOrNull;
      final s = context.s;
      final label =
          v?.label ?? (v?.isRoot ?? false ? s.originalVersion : '#$version');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MaterialBanner(
            content: Text(s.viewingVersion(label)),
            leading: const Icon(Icons.history),
            actions: [
              TextButton(
                onPressed: () =>
                    ref.read(previewVersionProvider(doc.id).notifier).set(null),
                child: Text(s.backToCurrent),
              ),
            ],
          ),
          Expanded(child: _pdf(context, client, url, key, surfaces)),
        ],
      );
    }
    if (doc.isPdfPreview) {
      // Volltextsuche aktiv? Treffer im PDF markieren und hinspringen.
      return _SearchablePdf(
        key: key,
        url: url,
        headers: client.imageHeaders,
        query: ref.watch(searchProvider),
        build: (params) => _pdf(context, client, url, key, surfaces, extra: params),
      );
    }
    return _other(context, client, url, key, surfaces);
  }

  Widget _pdf(
    BuildContext context,
    PaperlessClient client,
    String url,
    Key key,
    Surfaces surfaces, {
    _PdfExtras? extra,
  }) {
    return PdfViewer.uri(
      Uri.parse(url),
      key: key,
      // Kein Zwischenspeicher von pdfrx: nach Änderungen am Dokument (z. B.
      // Speicherpfad) liefert der Server „304“ mit anderem ETag – pdfrx bricht
      // dann mit „ETag does not match“ ab. Offline-Kopien verwaltet die App selbst.
      headers: {...client.imageHeaders, 'Cache-Control': 'no-store'},
      controller: extra?.controller,
      params: PdfViewerParams(
        onViewerReady: extra?.onReady,
        pagePaintCallbacks: extra?.paint,
        backgroundColor: surfaces.canvas,
        pageDropShadow: BoxShadow(
          color: Colors.black.withValues(alpha: 0.18),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
        loadingBannerBuilder: (_, _, _) =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        errorBannerBuilder: (_, error, _, _) => EmptyState(
          icon: Icons.broken_image_outlined,
          title: context.s.previewFailed,
          message: '$error',
        ),
      ),
    );
  }

  Widget _other(
    BuildContext context,
    PaperlessClient client,
    String url,
    Key key,
    Surfaces surfaces,
  ) {
    if (doc.isImage) {
      return InteractiveViewer(
        key: key,
        maxScale: 6,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Image.network(url, headers: client.imageHeaders),
          ),
        ),
      );
    }
    // Text, Office ohne Archiv-PDF …: OCR-Inhalt anzeigen.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        color: surfaces.list,
        child: SelectableText(
          doc.content,
          style: const TextStyle(fontSize: 13, height: 1.5),
        ),
      ),
    );
  }
}

class _Inspector extends ConsumerWidget {
  final Document doc;
  const _Inspector({required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final notes =
        ref.watch(notesProvider(doc.id)).value?.length ?? doc.notesCount;
    final ai = ref.watch(aiEnabledProvider);
    return DefaultTabController(
      length: ai ? 5 : 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: const EdgeInsets.symmetric(horizontal: 10),
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: const TextStyle(fontSize: 13),
            dividerColor: Surfaces.of(context).hairline,
            tabs: [
              Tab(height: 38, text: s.details),
              Tab(
                height: 38,
                text: notes > 0 ? '${s.notes} ($notes)' : s.notes,
              ),
              Tab(height: 38, text: s.content),
              Tab(height: 38, text: s.info),
              if (ai)
                Tab(
                  height: 38,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_awesome, size: 14),
                      const SizedBox(width: 4),
                      Text(s.chatTab),
                    ],
                  ),
                ),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                MetadataEditor(doc: doc),
                _NotesTab(docId: doc.id),
                _ContentTab(doc: doc),
                DocumentInfoTab(doc: doc),
                if (ai) ChatPanel(documentId: doc.id, compact: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotesTab extends ConsumerStatefulWidget {
  final int docId;
  const _NotesTab({required this.docId});

  @override
  ConsumerState<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends ConsumerState<_NotesTab> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  Future<void> _add() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(clientProvider).addNote(widget.docId, text);
      _ctrl.clear();
      ref.invalidate(notesProvider(widget.docId));
    } catch (e) {
      if (mounted) showMessage(context, errorText(context.s, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Note n) async {
    final s = context.s;
    final ok = await confirm(
      context,
      title: s.deleteNote,
      message: n.text,
      action: s.delete,
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(clientProvider).deleteNote(widget.docId, n.id);
      ref.invalidate(notesProvider(widget.docId));
    } catch (e) {
      if (mounted) showMessage(context, errorText(s, e), error: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final notes = ref.watch(notesProvider(widget.docId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TextField(
                controller: _ctrl,
                minLines: 2,
                maxLines: 6,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(hintText: s.newNote),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: _busy ? null : _add,
                child: Text(s.addNote),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: surfaces.hairline),
        Expanded(
          child: notes.when(
            loading: () =>
                const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            error: (e, _) => EmptyState(
              icon: Icons.error_outline,
              title: s.loadFailed,
              message: errorText(s, e),
            ),
            data: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.sticky_note_2_outlined,
                    title: s.noNotes,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final n = list[i];
                      return Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                        decoration: BoxDecoration(
                          color: surfaces.list,
                          borderRadius: BorderRadius.circular(kRadius),
                          border: Border.all(color: surfaces.hairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    [
                                      ?n.user,
                                      formatDateTime(context, n.created),
                                    ].join(' · '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: surfaces.muted,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _delete(n),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: Icon(
                                      Icons.delete_outline,
                                      size: 15,
                                      color: surfaces.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              n.text,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// Mehrere Dokumente gewählt: gemeinsame Aktionen.
class BulkPanel extends ConsumerWidget {
  final List<int> ids;
  const BulkPanel({super.key, required this.ids});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final meta = ref.watch(metaProvider);
    final actions = DocumentActions(context, ref);
    final selKey = ([...ids]..sort()).join(',');
    final counts = ref.watch(selectionDataProvider(selKey)).value;
    final n = ids.length;
    final docs =
        ref
            .watch(documentListProvider)
            .value
            ?.items
            .where((d) => ids.contains(d.id))
            .toList() ??
        [];

    Widget action(
      IconData icon,
      String label,
      VoidCallback onTap, {
      Color? color,
    }) => SizedBox(
      width: 300,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: color),
        label: Align(
          alignment: Alignment.centerLeft,
          child: Text(label, style: TextStyle(color: color)),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );

    return Column(
      children: [
        SizedBox(height: kTitlebarInset),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 120,
                    width: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        for (var i = docs.take(3).length - 1; i >= 0; i--)
                          Transform.translate(
                            offset: Offset((i - 1) * 26.0, i * -4.0),
                            child: Transform.rotate(
                              angle: (i - 1) * 0.08,
                              child: DocThumb(
                                docs[i].id,
                                width: 78,
                                height: 104,
                                radius: 6,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(s.nDocumentsSelected(ids.length), style: t.titleMedium),
                  const SizedBox(height: 20),
                  if (meta.inboxTagIds.isNotEmpty) ...[
                    action(
                      Icons.check,
                      s.markDone,
                      () => actions.markDone(ids),
                    ),
                    const SizedBox(height: 8),
                  ],
                  action(Icons.sell_outlined, s.addTags, () async {
                    final r = await pickTags(context, ref, {},
                        inSelection: counts?['tags'], total: n);
                    if (r != null && r.isNotEmpty) {
                      actions.bulk(ids, 'modify_tags', {
                        'add_tags': r.toList(),
                        'remove_tags': <int>[],
                      });
                    }
                  }),
                  const SizedBox(height: 8),
                  action(Icons.label_off_outlined, s.removeTags, () async {
                    final present = counts?['tags'] ??
                        {for (final t in docs.expand((d) => d.tags)) t: 1};
                    final r = await pickTags(context, ref, {},
                        title: s.removeTags,
                        inSelection: present,
                        total: n,
                        onlyPresent: true);
                    if (r != null && r.isNotEmpty) {
                      actions.bulk(ids, 'modify_tags', {
                        'add_tags': <int>[],
                        'remove_tags': r.toList(),
                      });
                    }
                  }),
                  const SizedBox(height: 8),
                  action(Icons.person_outline, s.setCorrespondent, () async {
                    final r = await pickNamed(
                      context,
                      ref,
                      NamedKind.correspondent,
                      null, inSelection: counts?['correspondents'], total: n,
                    );
                    if (r != null)
                      actions.bulk(ids, 'set_correspondent', {
                        'correspondent': r.id,
                      });
                  }),
                  const SizedBox(height: 8),
                  action(
                    Icons.description_outlined,
                    s.setDocumentType,
                    () async {
                      final r = await pickNamed(
                        context,
                        ref,
                        NamedKind.documentType,
                        null, inSelection: counts?['document_types'], total: n,
                    );
                      if (r != null)
                        actions.bulk(ids, 'set_document_type', {
                          'document_type': r.id,
                        });
                    },
                  ),
                  const SizedBox(height: 8),
                  action(Icons.folder_outlined, s.setStoragePath, () async {
                    final r = await pickNamed(
                      context,
                      ref,
                      NamedKind.storagePath,
                      null, inSelection: counts?['storage_paths'], total: n,
                    );
                    if (r != null)
                      actions.bulk(ids, 'set_storage_path', {
                        'storage_path': r.id,
                      });
                  }),
                  const SizedBox(height: 16),
                  action(Icons.folder_zip_outlined, s.downloadZip, () async {
                    final content = await showDialog<String>(
                      context: context,
                      builder: (c) => SimpleDialog(
                        title: Text(s.downloadZip),
                        children: [
                          for (final (v, l) in [
                            ('archive', s.zipArchived),
                            ('originals', s.zipOriginals),
                            ('both', s.zipBoth),
                          ])
                            SimpleDialogOption(
                              onPressed: () => Navigator.pop(c, v),
                              child: Text(l),
                            ),
                        ],
                      ),
                    );
                    if (content != null) actions.downloadZip(ids, content);
                  }),
                  const SizedBox(height: 8),
                  action(Icons.merge_type, s.merge, () => actions.merge(docs)),
                  const SizedBox(height: 8),
                  action(
                    Icons.mail_outline,
                    s.sendEmail,
                    () => showEmailDialog(context, docs),
                  ),
                  const SizedBox(height: 8),
                  action(
                    Icons.lock_person_outlined,
                    s.permissions,
                    () => showPermissionsDialog(context, ids),
                  ),
                  const SizedBox(height: 8),
                  action(
                    Icons.rotate_right,
                    s.rotateRight,
                    () => actions.rotate(ids, 90),
                  ),
                  const SizedBox(height: 8),
                  action(
                    Icons.document_scanner_outlined,
                    s.reprocess,
                    () => actions.reprocess(ids),
                  ),
                  const SizedBox(height: 16),
                  action(
                    Icons.delete_outline,
                    s.delete,
                    () => actions.delete(ids),
                    color: scheme.error,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Inhalt (OCR-Text) anzeigen und bearbeiten – Paperless sucht in diesem Text.
class _ContentTab extends ConsumerStatefulWidget {
  final Document doc;
  const _ContentTab({required this.doc});

  @override
  ConsumerState<_ContentTab> createState() => _ContentTabState();
}

class _ContentTabState extends ConsumerState<_ContentTab> {
  TextEditingController? _edit;
  bool _saving = false;

  late final _pending = PendingEdit(
    isDirty: () => _edit != null && _edit!.text != widget.doc.content,
    save: _save,
    discard: _cancel,
  );

  @override
  void initState() {
    super.initState();
    UnsavedChanges.instance.add(_pending);
  }

  @override
  void didUpdateWidget(covariant _ContentTab old) {
    super.didUpdateWidget(old);
    if (old.doc.id != widget.doc.id) _cancel();
  }

  @override
  void dispose() {
    UnsavedChanges.instance.remove(_pending);
    _edit?.dispose();
    super.dispose();
  }

  void _cancel() {
    _edit?.dispose();
    _edit = null;
    if (mounted) setState(() {});
  }

  Future<bool> _save() async {
    final s = context.s;
    final text = _edit!.text;
    if (text == widget.doc.content) {
      _cancel();
      return true;
    }
    setState(() => _saving = true);
    try {
      final updated = await ref.read(clientProvider).updateDocument(widget.doc.id, {'content': text});
      if (!mounted) return true;
      DocumentActions(context, ref).applyUpdated(updated);
      showMessage(context, s.saved);
      _cancel();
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
    final s = context.s;
    final edit = _edit;
    final style = const TextStyle(fontSize: 12.5, height: 1.5);
    if (edit == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(children: [
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _edit = TextEditingController(text: widget.doc.content)),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: Text(s.editContent),
            ),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SelectableText(widget.doc.content.isEmpty ? s.noContent : widget.doc.content, style: style),
          ),
        ),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.editContentHint, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        Expanded(
          child: TextField(
            controller: edit,
            autofocus: true,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            style: style,
          ),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: _saving ? null : _cancel, child: Text(s.cancel)),
          const SizedBox(width: 8),
          FilledButton(onPressed: _saving ? null : _save, child: Text(s.save)),
        ]),
      ]),
    );
  }
}


class _PdfExtras {
  final PdfViewerController controller;
  final PdfViewerReadyCallback onReady;
  final List<PdfViewerPagePaintCallback> paint;
  const _PdfExtras(this.controller, this.onReady, this.paint);
}

/// PDF-Vorschau, die die Wörter der Volltextsuche markiert, zum ersten
/// Treffer springt und oben rechts „Treffer 1/3 ‹ ›“ anbietet.
class _SearchablePdf extends StatefulWidget {
  final String url;
  final Map<String, String> headers;
  final String query;
  final Widget Function(_PdfExtras) build;
  const _SearchablePdf({
    super.key,
    required this.url,
    required this.headers,
    required this.query,
    required this.build,
  });
  @override
  State<_SearchablePdf> createState() => _SearchablePdfState();
}

class _SearchablePdfState extends State<_SearchablePdf> {
  final _controller = PdfViewerController();
  late final _searcher = PdfTextSearcher(_controller)..addListener(_changed);
  bool _ready = false;

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Suchbegriffe ohne Paperless-Syntax (tag:, AND, Anführungszeichen …).
  static Pattern? patternFor(String q) {
    final words = q
        .replaceAll(RegExp(r'[\w_]+:\S*'), ' ')
        .replaceAll(RegExp(r'["()*]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2 && !const {'AND', 'OR', 'NOT'}.contains(w))
        .map(RegExp.escape)
        .toList();
    if (words.isEmpty) return null;
    return RegExp(words.join('|'), caseSensitive: false);
  }

  void _search() {
    if (!_ready) return;
    final p = patternFor(widget.query);
    if (p == null) {
      _searcher.resetTextSearch();
    } else {
      _searcher.startTextSearch(p, goToFirstMatch: true);
    }
  }

  @override
  void didUpdateWidget(_SearchablePdf old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) _search();
  }

  @override
  void dispose() {
    _searcher.removeListener(_changed);
    _searcher.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    final n = _searcher.matches.length;
    final i = _searcher.currentIndex;
    return Stack(children: [
      Positioned.fill(
        child: widget.build(_PdfExtras(
          _controller,
          (document, controller) {
            _ready = true;
            _search();
          },
          [_searcher.pageTextMatchPaintCallback],
        )),
      ),
      if (n > 0)
        Positioned(
          top: 10,
          right: 10,
          child: Material(
            elevation: 2,
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.search, size: 16, color: scheme.accentText),
                const SizedBox(width: 6),
                Text(s.matchOf((i ?? 0) + 1, n), style: const TextStyle(fontSize: 12.5)),
                IconButton(
                  tooltip: s.previousMatch,
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  onPressed: () => _searcher.goToPrevMatch(),
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
                IconButton(
                  tooltip: s.nextMatch,
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  onPressed: () => _searcher.goToNextMatch(),
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
              ]),
            ),
          ),
        ),
    ]);
  }
}


/// Geöffnete Dokumente still offline merken (wenn eingeschaltet).
class _RememberOffline extends ConsumerStatefulWidget {
  final Document doc;
  final Widget child;
  const _RememberOffline({required this.doc, required this.child});
  @override
  ConsumerState<_RememberOffline> createState() => _RememberOfflineState();
}

class _RememberOfflineState extends ConsumerState<_RememberOffline> {
  @override
  void initState() {
    super.initState();
    _remember();
  }

  @override
  void didUpdateWidget(_RememberOffline old) {
    super.didUpdateWidget(old);
    if (old.doc.id != widget.doc.id || old.doc.modified != widget.doc.modified) _remember();
  }

  void _remember() {
    final d = widget.doc;
    // Kurz warten: schnelles Durchblättern lädt nicht jedes Dokument.
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && widget.doc.id == d.id) ref.read(offlineSaverProvider).remember(d);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
