import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paperless_desk/core/state/documents.dart';

void main() {
  test('Erneuter Klick auf das ausgewählte Dokument schließt die Ansicht', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final sel = c.read(selectionProvider.notifier);
    sel.click(5);
    expect(c.read(selectionProvider).ids, {5});
    sel.click(7);
    expect(c.read(selectionProvider).ids, {7});
    sel.click(7);
    expect(c.read(selectionProvider).ids, isEmpty);
    // Mehrfachauswahl: Klick auf eines davon wählt nur dieses
    sel.click(1);
    sel.click(2, toggle: true);
    sel.click(2);
    expect(c.read(selectionProvider).ids, {2});
  });
}
