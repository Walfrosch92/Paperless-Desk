import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/drag_out.dart';

import '../../core/state/documents.dart';
import '../../core/state/upload_queue.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import 'upload_actions.dart';

/// Kachel unten in der Seitenleiste: Fortschritt der Uploads. Klick öffnet
/// die Liste.
class UploadStatusTile extends ConsumerWidget {
  const UploadStatusTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final items = ref.watch(uploadQueueProvider);
    if (items.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final surfaces = Surfaces.of(context);
    final active = items.where((i) => !i.finished).toList();
    final failed = items.where((i) => i.phase == UploadPhase.failed).length;
    final done = items.where((i) => i.phase == UploadPhase.done).length;

    final uploading = active.where((i) => i.phase == UploadPhase.uploading).firstOrNull;
    final String label;
    if (active.isNotEmpty) {
      label = uploading != null
          ? s.uploadingFile(uploading.name)
          : s.processingN(active.length);
    } else if (failed > 0) {
      label = s.uploadsFailed(failed);
    } else {
      label = s.uploadsDone(done);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Material(
        // Dezent getönt statt Signalrot – auch im dunklen Modus.
        color: failed > 0 && active.isEmpty
            ? Color.alphaBlend(scheme.error.withValues(alpha: 0.14), surfaces.sidebar)
            : scheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(kRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadius),
          onTap: () => showDialog(context: context, builder: (_) => const _UploadList()),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              SizedBox(
                width: 22,
                height: 22,
                child: active.isNotEmpty
                    ? CircularProgressIndicator(
                        strokeWidth: 2.4,
                        value: uploading?.progress,
                        backgroundColor: surfaces.hairline)
                    : Icon(failed > 0 ? Icons.error_outline : Icons.check_circle_outline,
                        size: 20, color: failed > 0 ? scheme.error : scheme.accentText),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _UploadList extends ConsumerWidget {
  const _UploadList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final items = ref.watch(uploadQueueProvider);
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(s.uploads),
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
      content: SizedBox(
        width: 480,
        height: 360,
        child: items.isEmpty
            ? EmptyState(icon: Icons.upload_outlined, title: s.noUploads)
            : ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: surfaces.hairline),
                itemBuilder: (_, i) {
                  final it = items[items.length - 1 - i];
                  final (icon, color, text) = switch (it.phase) {
                    UploadPhase.waiting => (Icons.schedule, surfaces.muted, s.waiting),
                    UploadPhase.uploading => (
                        Icons.upload,
                        scheme.accentText,
                        '${s.uploading} ${(it.progress * 100).round()} %'
                      ),
                    UploadPhase.processing => (Icons.hourglass_top, scheme.accentText, s.processing),
                    UploadPhase.done => (Icons.check_circle, const Color(0xFF3FA66B), s.finished),
                    UploadPhase.failed => (
                        Icons.error,
                        scheme.error,
                        it.message ?? (it.error != null ? errorText(s, it.error!) : s.failed)
                      ),
                  };
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: Icon(icon, color: color, size: 20),
                    title: Text(it.name, overflow: TextOverflow.ellipsis),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
                      if (it.phase == UploadPhase.uploading)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: LinearProgressIndicator(value: it.progress, minHeight: 3),
                        ),
                    ]),
                    trailing: switch (it.phase) {
                      UploadPhase.failed => ToolButton(
                          icon: Icons.refresh,
                          tooltip: s.retry,
                          onPressed: () => ref.read(uploadQueueProvider.notifier).retry(it.id)),
                      UploadPhase.done when it.documentId != null => TextButton(
                          onPressed: () {
                            ref.read(sidebarProvider.notifier).select(const AllItem());
                            ref.read(selectionProvider.notifier).only(it.documentId!);
                            Navigator.pop(context);
                          },
                          child: Text(s.show)),
                      _ => null,
                    },
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => ref.read(uploadQueueProvider.notifier).clearFinished(),
          child: Text(s.clearFinished),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(s.close)),
      ],
    );
  }
}

/// Ablagefläche über dem ganzen Fenster: Dateien hineinziehen → Upload.
/// Mit gedrückter ⌥/Alt-Taste öffnet sich vorher der Dialog für Angaben.
class WindowDropZone extends ConsumerStatefulWidget {
  final Widget child;
  const WindowDropZone({super.key, required this.child});

  @override
  ConsumerState<WindowDropZone> createState() => _WindowDropZoneState();
}

class _WindowDropZoneState extends ConsumerState<WindowDropZone> {
  bool _over = false;

  /// Fertig verarbeitete Uploads: Bearbeitung gleich anbieten.
  void _offerEdit(List<UploadItem>? before, List<UploadItem> now) {
    final wasDone = {
      for (final i in before ?? const <UploadItem>[])
        if (i.phase == UploadPhase.done) i.id,
    };
    final fresh = [
      for (final i in now)
        if (i.phase == UploadPhase.done && i.documentId != null && !wasDone.contains(i.id)) i,
    ];
    if (fresh.isEmpty) return;
    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final it = fresh.last;
    final name = it.meta.title?.trim().isNotEmpty == true
        ? it.meta.title!.trim()
        : it.path.split(RegExp(r'[/\\]')).last;
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 10),
      behavior: SnackBarBehavior.floating,
      width: 460,
      content: Text(fresh.length == 1 ? s.uploadReady(name) : s.uploadsReady(fresh.length)),
      action: SnackBarAction(
        label: fresh.length == 1 ? s.editNow : s.show,
        onPressed: () {
          if (fresh.length == 1) {
            ref.read(sidebarProvider.notifier).select(const AllItem());
            ref.read(selectionProvider.notifier).only(it.documentId!);
          } else {
            ref.read(sidebarProvider.notifier).select(const InboxItem());
          }
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    ref.listen(uploadQueueProvider, _offerEdit);
    return DropTarget(
      // Eigenes Herausziehen nicht als Upload behandeln.
      onDragEntered: (_) => setState(() => _over = !draggingOut),
      onDragExited: (_) => setState(() => _over = false),
      onDragDone: (d) {
        setState(() => _over = false);
        if (draggingOut) return;
        final paths = d.files.map((f) => f.path).toList();
        if (paths.isEmpty) return;
        if (HardwareKeyboardAlt.pressed) {
          showUploadDialog(context, ref, paths);
        } else {
          quickUpload(context, ref, paths);
        }
      },
      child: Stack(children: [
        widget.child,
        if (_over)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                color: scheme.surface.withValues(alpha: 0.82),
                padding: const EdgeInsets.all(28),
                child: CustomPaint(
                  painter: _DashedBorder(scheme.accentText),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.file_download_outlined, size: 56, color: scheme.accentText),
                      const SizedBox(height: 12),
                      Text(s.dropToUpload,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(color: scheme.accentText)),
                      const SizedBox(height: 6),
                      Text(s.dropAltHint(isMac ? '⌥' : 'Alt'),
                          style: TextStyle(color: Surfaces.of(context).muted)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class HardwareKeyboardAlt {
  static bool get pressed => HardwareKeyboard.instance.isAltPressed;
}

class _DashedBorder extends CustomPainter {
  final Color color;
  _DashedBorder(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(18)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 10), paint);
        d += 18;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder old) => old.color != color;
}
