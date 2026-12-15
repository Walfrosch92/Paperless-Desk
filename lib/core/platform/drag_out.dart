import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../api/models.dart';
import '../state/session.dart';

const _channel = MethodChannel('paperless_desk/drag');

/// Gerade läuft ein eigenes Herausziehen – das eigene Fenster soll die Datei
/// dann nicht als neuen Upload annehmen.
bool draggingOut = false;

String dragFileName(Document d) {
  final base = (d.title.isEmpty ? 'document-${d.id}' : d.title)
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .trim();
  if (d.archivedFileName != null) return '$base.pdf';
  final orig = d.originalFileName ?? 'document-${d.id}.pdf';
  final dot = orig.lastIndexOf('.');
  return dot > 0 ? '$base${orig.substring(dot)}' : base;
}

/// Datei in einen eigenen Temp-Ordner laden (einmal je Fassung des Dokuments).
Future<String> _fileFor(WidgetRef ref, Document d) async {
  final tmp = await getTemporaryDirectory();
  final stamp = d.modified?.millisecondsSinceEpoch ?? 0;
  final dir = Directory('${tmp.path}${Platform.pathSeparator}paperless-desk-drag'
      '${Platform.pathSeparator}${d.id}-$stamp');
  final path = '${dir.path}${Platform.pathSeparator}${dragFileName(d)}';
  final f = File(path);
  if (await f.exists() && await f.length() > 0) return path;
  await dir.create(recursive: true);
  await ref.read(clientProvider).download(d.id, path);
  return path;
}

/// Dokument aus der App herausziehen (Finder, Explorer, Mail, Schreibtisch …).
/// Wird beim Beginn einer Ziehbewegung aufgerufen, solange die Maustaste
/// gedrückt ist.
Future<void> dragOutDocument(WidgetRef ref, Document d) async {
  if (!(Platform.isMacOS || Platform.isWindows) || draggingOut) return;
  draggingOut = true;
  try {
    final path = await _fileFor(ref, d);
    await _channel.invokeMethod('startDrag', {'path': path});
  } catch (_) {
    // Download fehlgeschlagen oder abgebrochen – still ignorieren.
  } finally {
    // Kurz warten: das Ablegen im eigenen Fenster kommt evtl. danach an.
    Future.delayed(const Duration(milliseconds: 600), () => draggingOut = false);
  }
}

/// Macht [child] zum Ziehgriff für [doc]: Klicks bleiben Klicks, erst eine
/// Ziehbewegung startet das Herausziehen.
class DocDragOut extends ConsumerWidget {
  final Document doc;
  final Widget child;
  const DocDragOut({super.key, required this.doc, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(Platform.isMacOS || Platform.isWindows)) return child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => dragOutDocument(ref, doc),
      child: child,
    );
  }
}
