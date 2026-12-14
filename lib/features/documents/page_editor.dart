import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/api/models.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';

typedef PageEditResult = ({
  List<Map<String, dynamic>> operations,
  bool updateDocument,
  bool deleteOriginal,
});

class _Page {
  final int orig;
  int rotate = 0;
  bool removed = false;
  bool splitAfter = false;
  _Page(this.orig);
}

/// Seiten drehen, entfernen, umsortieren, teilen (Paperless „edit_pdf“).
Future<PageEditResult?> showPageEditor(BuildContext context, WidgetRef ref, Document doc) =>
    showDialog<PageEditResult>(
      context: context,
      builder: (_) => _PageEditor(doc: doc),
    );

class _PageEditor extends ConsumerStatefulWidget {
  final Document doc;
  const _PageEditor({required this.doc});
  @override
  ConsumerState<_PageEditor> createState() => _PageEditorState();
}

class _PageEditorState extends ConsumerState<_PageEditor> {
  List<_Page>? _pages;
  bool _replace = true;
  bool _deleteOriginal = false;

  List<_Page> get _kept => _pages!.where((p) => !p.removed).toList();

  int get _docCount {
    final kept = _kept;
    var n = 1;
    for (var i = 0; i < kept.length - 1; i++) {
      if (kept[i].splitAfter) n++;
    }
    return n;
  }

  bool get _changed {
    final p = _pages;
    if (p == null) return false;
    for (var i = 0; i < p.length; i++) {
      if (p[i].orig != i + 1 || p[i].rotate % 360 != 0 || p[i].removed || p[i].splitAfter) return true;
    }
    return false;
  }

  List<Map<String, dynamic>> _operations() {
    final ops = <Map<String, dynamic>>[];
    final kept = _kept;
    var doc = 0;
    for (var i = 0; i < kept.length; i++) {
      final p = kept[i];
      ops.add({
        'page': p.orig,
        if (p.rotate % 360 != 0) 'rotate': p.rotate % 360,
        'doc': doc,
      });
      if (p.splitAfter && i < kept.length - 1) doc++;
    }
    return ops;
  }

  void _move(int i, int delta) {
    final p = _pages!;
    final j = i + delta;
    if (j < 0 || j >= p.length) return;
    setState(() {
      final x = p.removeAt(i);
      p.insert(j, x);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final client = ref.watch(clientProvider);
    final size = MediaQuery.sizeOf(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(32),
      child: SizedBox(
        width: (size.width - 64).clamp(600, 1100),
        height: (size.height - 64).clamp(420, 820),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
            child: Text(s.editPages.replaceAll(' …', ''), style: Theme.of(context).textTheme.titleLarge),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(s.pageEditorHint, style: TextStyle(color: surfaces.muted, fontSize: 13)),
          ),
          Divider(height: 1, color: surfaces.hairline),
          Expanded(
            child: ColoredBox(
              color: surfaces.canvas,
              child: PdfDocumentViewBuilder.uri(
                Uri.parse(client.previewUrl(widget.doc.id)),
                headers: client.imageHeaders,
                loadingBuilder: (_) => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                errorBuilder: (_, e, _) =>
                    EmptyState(icon: Icons.broken_image_outlined, title: s.previewFailed, message: '$e'),
                builder: (context, document) {
                  if (document == null) {
                    return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                  }
                  _pages ??= [for (var i = 1; i <= document.pages.length; i++) _Page(i)];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Wrap(
                      runSpacing: 16,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (var i = 0; i < _pages!.length; i++) ...[
                          _card(context, document, i),
                          if (i < _pages!.length - 1) _splitToggle(context, _pages![i]),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          Divider(height: 1, color: surfaces.hairline),
          if (_pages != null) _footer(context),
        ]),
      ),
    );
  }

  Widget _card(BuildContext context, PdfDocument document, int i) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final p = _pages![i];
    return SizedBox(
      width: 150,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 150,
          height: 190,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: surfaces.list,
            borderRadius: BorderRadius.circular(kRadius),
            border: Border.all(color: p.removed ? scheme.error : surfaces.hairline, width: p.removed ? 2 : 1),
          ),
          child: Stack(children: [
            Positioned.fill(
              child: Opacity(
                opacity: p.removed ? 0.25 : 1,
                child: RotatedBox(
                  quarterTurns: (p.rotate ~/ 90) % 4,
                  child: PdfPageView(document: document, pageNumber: p.orig, maximumDpi: 72),
                ),
              ),
            ),
            if (p.removed)
              Center(child: Icon(Icons.delete_outline, size: 40, color: scheme.error)),
          ]),
        ),
        const SizedBox(height: 4),
        Text(s.pageN(p.orig), style: TextStyle(fontSize: 12, color: surfaces.muted)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _mini(Icons.chevron_left, s.moveEarlier, i == 0 ? null : () => _move(i, -1)),
          _mini(Icons.rotate_left, s.rotateLeft, () => setState(() => p.rotate = (p.rotate + 270) % 360)),
          _mini(Icons.rotate_right, s.rotateRight, () => setState(() => p.rotate = (p.rotate + 90) % 360)),
          _mini(p.removed ? Icons.restore_from_trash_outlined : Icons.delete_outline,
              p.removed ? s.keepPage : s.removePage, () => setState(() => p.removed = !p.removed),
              color: p.removed ? scheme.error : null),
          _mini(Icons.chevron_right, s.moveLater,
              i == _pages!.length - 1 ? null : () => _move(i, 1)),
        ]),
      ]),
    );
  }

  Widget _mini(IconData icon, String tip, VoidCallback? onTap, {Color? color}) => Tooltip(
        message: tip,
        child: IconButton(
          onPressed: onTap,
          icon: Icon(icon, size: 17, color: color),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: EdgeInsets.zero,
        ),
      );

  Widget _splitToggle(BuildContext context, _Page p) {
    final scheme = Theme.of(context).colorScheme;
    final surfaces = Surfaces.of(context);
    return Tooltip(
      message: context.s.splitHere,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => p.splitAfter = !p.splitAfter),
        child: SizedBox(
          width: 34,
          height: 190,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Expanded(
              child: VerticalDivider(
                width: 2,
                thickness: p.splitAfter ? 2 : 1,
                color: p.splitAfter ? scheme.accentText : surfaces.hairline,
              ),
            ),
            Icon(Icons.content_cut, size: 18, color: p.splitAfter ? scheme.accentText : surfaces.muted),
            Expanded(
              child: VerticalDivider(
                width: 2,
                thickness: p.splitAfter ? 2 : 1,
                color: p.splitAfter ? scheme.accentText : surfaces.hairline,
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final kept = _kept;
    final docs = _docCount;
    final valid = kept.isNotEmpty && _changed;
    final single = docs == 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 16, 14),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kept.isEmpty ? s.noPagesLeft : s.pagesResult(docs, kept.length),
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: kept.isEmpty ? Theme.of(context).colorScheme.error : null)),
            const SizedBox(height: 4),
            Wrap(spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (single) ...[
                _radio(s.replaceOriginal, _replace, () => setState(() => _replace = true)),
                _radio(s.asNewDocuments, !_replace, () => setState(() => _replace = false)),
              ],
              if (!single || !_replace)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Checkbox(
                    value: _deleteOriginal,
                    onChanged: (v) => setState(() => _deleteOriginal = v ?? false),
                  ),
                  Text(s.deleteOriginalAfter, style: TextStyle(fontSize: 13, color: surfaces.muted)),
                ]),
            ]),
          ]),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(context, (
                    operations: _operations(),
                    updateDocument: single && _replace,
                    deleteOriginal: !(single && _replace) && _deleteOriginal,
                  ))
              : null,
          child: Text(s.apply),
        ),
      ]),
    );
  }

  Widget _radio(String label, bool selected, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                size: 18, color: selected ? Theme.of(context).colorScheme.accentText : null),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 13)),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Zusammenfügen
// ---------------------------------------------------------------------------

typedef MergeResult = ({List<int> order, int? metadataFrom, bool deleteOriginals});

Future<MergeResult?> showMergeDialog(BuildContext context, List<Document> docs) =>
    showDialog<MergeResult>(context: context, builder: (_) => _MergeDialog(docs: docs));

class _MergeDialog extends StatefulWidget {
  final List<Document> docs;
  const _MergeDialog({required this.docs});
  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
  late final List<Document> _order = [...widget.docs];
  late int? _meta = widget.docs.firstOrNull?.id;
  bool _delete = false;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    String title(Document d) => d.title.isEmpty ? '#${d.id}' : d.title;
    return AlertDialog(
      title: Text(s.mergeTitle),
      content: SizedBox(
        width: 480,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.mergeHint, style: TextStyle(fontSize: 13, color: surfaces.muted)),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: ListView(shrinkWrap: true, children: [
              for (var i = 0; i < _order.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 22, child: Text('${i + 1}.', style: TextStyle(color: surfaces.muted))),
                    DocThumb(_order[i].id, width: 28, height: 36, radius: 3),
                    const SizedBox(width: 10),
                    Expanded(child: Text(title(_order[i]), overflow: TextOverflow.ellipsis)),
                    IconButton(
                      tooltip: s.moveEarlier,
                      onPressed: i == 0
                          ? null
                          : () => setState(() => _order.insert(i - 1, _order.removeAt(i))),
                      icon: const Icon(Icons.arrow_upward, size: 17),
                    ),
                    IconButton(
                      tooltip: s.moveLater,
                      onPressed: i == _order.length - 1
                          ? null
                          : () => setState(() => _order.insert(i + 1, _order.removeAt(i))),
                      icon: const Icon(Icons.arrow_downward, size: 17),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _meta,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.metadataFrom),
            items: [
              for (final d in _order)
                DropdownMenuItem(value: d.id, child: Text(title(d), overflow: TextOverflow.ellipsis)),
              DropdownMenuItem(value: null, child: Text(s.noMetadata)),
            ],
            onChanged: (v) => setState(() => _meta = v),
          ),
          CheckboxListTile(
            value: _delete,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(s.deleteOriginals),
            onChanged: (v) => setState(() => _delete = v ?? false),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            order: [for (final d in _order) d.id],
            metadataFrom: _meta,
            deleteOriginals: _delete,
          )),
          child: Text(s.merge.replaceAll(' …', '')),
        ),
      ],
    );
  }
}
