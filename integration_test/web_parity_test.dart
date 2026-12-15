// Gezielter Test: Massenbearbeitung in der Verwaltung, Pfad testen, Auswahl-Anzahlen, Server-Update-Hinweis.
//   python3 tool/mock_paperless/server.py 8765 &
//   flutter test integration_test/web_parity_test.dart -d macos
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paperless_desk/app.dart';
import 'package:paperless_desk/core/state/documents.dart';
import 'package:paperless_desk/core/state/metadata.dart';
import 'package:paperless_desk/core/state/session.dart';
import 'package:paperless_desk/core/storage/config_store.dart';

const snapshotDir = String.fromEnvironment('SNAPSHOT_DIR');

Future<void> settle(WidgetTester tester, [int ms = 1500]) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> snap(WidgetTester tester, String name) async {
  if (snapshotDir.isEmpty) return;
  await tester.pump();
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final image = await layer.toImage(view.paintBounds, pixelRatio: 1.5);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$snapshotDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
}
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Funktionen wie in der Weboberfläche', (tester) async {
    await initializeDateFormatting();
    final config = await ConfigStore.open(test: true);
    await config.resetAll();
    await config.setLanguage('de');
    await config.saveConnection('http://127.0.0.1:8765', 'testtoken');
    final container = ProviderContainer(overrides: [configProvider.overrideWithValue(config)]);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PaperlessDeskApp()));
    await settle(tester, 3500);

    // 4) Hinweis auf neue Paperless-Version (Admin)
    expect(find.text('Paperless-ngx 2.99.0 ist verfügbar.'), findsOneWidget);
    await snap(tester, 'w1_server_update');
    await tester.tap(find.descendant(
        of: find.ancestor(of: find.text('Paperless-ngx 2.99.0 ist verfügbar.'), matching: find.byType(Row)).first,
        matching: find.byIcon(Icons.close)));
    await settle(tester, 600);
    expect(find.text('Paperless-ngx 2.99.0 ist verfügbar.'), findsNothing);
    expect(config.dismissedServerVersion, '2.99.0');

    // 3) Auswahl-Anzahlen: zwei Dokumente auswählen, Tags hinzufügen
    container.read(sidebarProvider.notifier).select(const AllItem());
    await settle(tester, 2000);
    final sel = container.read(selectionProvider.notifier);
    sel.click(1);
    sel.click(2, toggle: true);
    await settle(tester, 2000);
    await tester.tap(find.text('Tags hinzufügen …'));
    await settle(tester, 1000);
    expect(find.textContaining(' von 2'), findsWidgets);
    await snap(tester, 'w2_selection_counts');
    await tester.tap(find.text('Abbrechen').last);
    await settle(tester, 600);
    sel.clear();
    await settle(tester, 600);

    // 1) Massenbearbeitung in der Verwaltung
    container.read(sidebarProvider.notifier).select(const ManageItem());
    await settle(tester, 1500);
    final before = container.read(metaProvider).tagList.length;
    await snap(tester, "w3a_manage");
    await tester.tap(find.byType(Checkbox).hitTestable().at(0));
    await settle(tester, 500);
    await tester.tap(find.byType(Checkbox).hitTestable().at(2)); // Kopfzeile + erste Zeile → zweite Zeile
    await settle(tester, 500);
    expect(find.text('2 ausgewählt'), findsOneWidget);
    await snap(tester, 'w3_manage_bulk');
    await tester.tap(find.text('Berechtigungen …'));
    await settle(tester, 1200);
    expect(find.text('2 Einträge'), findsOneWidget);
    await snap(tester, 'w4_manage_bulk_permissions');
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Speichern')));
    await settle(tester, 1200);
    await tester.tap(find.widgetWithText(FilledButton, 'Löschen'));
    await settle(tester, 800);
    expect(find.text('2 Einträge löschen?'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Löschen')));
    await settle(tester, 2500);
    expect(container.read(metaProvider).tagList.length, before - 2);

    // 2) Speicherpfad testen
    await tester.tap(find.text('Speicherpfade'));
    await settle(tester, 1000);
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await settle(tester, 2000);
    final pathField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Pfad');
    await tester.enterText(pathField, '{{ correspondent }}/{{ created_year }}/{{ title }}');
    await tester.tap(find.text('Pfad testen'));
    await settle(tester, 1500);
    expect(find.textContaining('/2026/'), findsOneWidget);
    await snap(tester, 'w5_path_test_ok');
    tester.widget<TextField>(pathField).controller!.text = '{{ unknown }}/{{ title';
    await tester.pump();
    await tester.tap(find.text('Pfad testen'));
    await settle(tester, 1500);
    expect(find.textContaining('Ungültiger Pfad'), findsOneWidget);
    await snap(tester, 'w6_path_test_invalid');

    await config.resetAll();
  });
}
