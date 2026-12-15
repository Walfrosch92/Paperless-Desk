import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/state/offline.dart';
import '../../core/storage/offline_cache.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/widgets.dart';

/// Offline gespeicherte Dokumente lesen – auch ohne Verbindung zum Server.
Future<void> showOfflineScreen(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const OfflineScreen()),
    );

final _offlineBytesProvider = FutureProvider.autoDispose.family<Uint8List?, int>((ref, id) async {
  final cache = await ref.watch(offlineCacheProvider.future);
  return cache?.bytes(id);
});

class OfflineScreen extends ConsumerStatefulWidget {
  const OfflineScreen({super.key});
  @override
  ConsumerState<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends ConsumerState<OfflineScreen> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final t = Theme.of(context).textTheme;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final docs = ref.watch(offlineDocsProvider).value ?? const <OfflineDoc>[];
    final sel = docs.where((d) => d.id == _selected).firstOrNull ?? docs.firstOrNull;

    return Scaffold(
      backgroundColor: surfaces.list,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: kTitlebarInset),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 16, 8),
          child: Row(children: [
            IconButton(
              tooltip: s.close,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 6),
            Icon(Icons.offline_pin_outlined, color: scheme.accentText),
            const SizedBox(width: 10),
            Text(s.offlineDocuments, style: t.titleMedium),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: surfaces.selection,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(s.offlineReadOnly, style: const TextStyle(fontSize: 11.5)),
            ),
          ]),
        ),
        Divider(height: 1, color: surfaces.hairline),
        Expanded(
          child: docs.isEmpty
              ? EmptyState(icon: Icons.cloud_off_outlined, title: s.offlineNone)
              : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(
                    width: 320,
                    child: ListView(children: [
                      for (final d in docs)
                        ListTile(
                          selected: d.id == sel?.id,
                          selectedTileColor: surfaces.selection,
                          selectedColor: scheme.onSurface,
                          leading: Icon(
                              d.pinned ? Icons.offline_pin : Icons.description_outlined,
                              size: 20),
                          title: Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: d.subtitle.isEmpty
                              ? null
                              : Text(d.subtitle, style: TextStyle(fontSize: 12, color: surfaces.muted)),
                          onTap: () => setState(() => _selected = d.id),
                        ),
                    ]),
                  ),
                  VerticalDivider(width: 1, color: surfaces.hairline),
                  Expanded(
                    child: ColoredBox(
                      color: surfaces.canvas,
                      child: sel == null ? const SizedBox() : _OfflineViewer(doc: sel),
                    ),
                  ),
                ]),
        ),
      ]),
    );
  }
}

class _OfflineViewer extends ConsumerWidget {
  final OfflineDoc doc;
  const _OfflineViewer({required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(_offlineBytesProvider(doc.id));
    final data = bytes.value;
    if (data == null) {
      return bytes.isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : EmptyState(icon: Icons.broken_image_outlined, title: context.s.previewFailed);
    }
    if (doc.isPdf) {
      return PdfViewer.data(data, key: ValueKey('offline-${doc.id}'), sourceName: 'offline-${doc.id}');
    }
    return InteractiveViewer(
      maxScale: 6,
      child: Center(child: Padding(padding: const EdgeInsets.all(16), child: Image.memory(data))),
    );
  }
}
