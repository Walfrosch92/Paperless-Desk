import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';

/// Ein Editor mit möglicherweise ungespeicherten Änderungen (Metadaten, Inhalt).
class PendingEdit {
  final bool Function() isDirty;
  final Future<bool> Function() save;
  final void Function() discard;
  const PendingEdit({required this.isDirty, required this.save, required this.discard});
}

/// Offene Editoren der Detailansicht melden sich hier an.
class UnsavedChanges {
  UnsavedChanges._();
  static final instance = UnsavedChanges._();
  final _edits = <PendingEdit>{};

  void add(PendingEdit e) => _edits.add(e);
  void remove(PendingEdit e) => _edits.remove(e);
  List<PendingEdit> get dirty => [for (final e in _edits) if (e.isDirty()) e];
}

/// Vor dem Wechsel/Schließen des Dokuments: bei ungespeicherten Änderungen
/// nachfragen – „Speichern“ oder „Verwerfen“. Esc/Daneben-Klicken = bleiben.
/// Liefert true, wenn weitergemacht werden darf.
Future<bool> confirmLeaveDocument(BuildContext context) async {
  final dirty = UnsavedChanges.instance.dirty;
  if (dirty.isEmpty) return true;
  final s = context.s;
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.unsavedTitle),
      content: Text(s.unsavedMessage),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, 'discard'), child: Text(s.discard)),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: Text(s.save)),
      ],
    ),
  );
  if (choice == 'discard') {
    for (final e in dirty) {
      e.discard();
    }
    return true;
  }
  if (choice == 'save') {
    for (final e in dirty) {
      if (!await e.save()) return false;
    }
    return true;
  }
  return false;
}
