// Gezielter Test: Seitenleistenkopf, Inhalt bearbeiten, Nachfrage bei ungespeicherten Änderungen, Einstellungsseiten.
//   python3 tool/mock_paperless/server.py 8765 &
//   flutter test integration_test/editing_test.dart -d macos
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
import 'package:paperless_desk/core/state/server.dart';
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

  testWidgets('Inhalt bearbeiten', (tester) async {
    await initializeDateFormatting();
    final config = await ConfigStore.open(test: true);
    await config.resetAll();
    await config.setLanguage('de');
    await config.saveConnection('http://127.0.0.1:8765', 'testtoken');
    final container = ProviderContainer(overrides: [configProvider.overrideWithValue(config)]);
    await container.read(appSettingsProvider.notifier).setTheme('dark');
    await container.read(appSettingsProvider.notifier).setAccent('server');

    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PaperlessDeskApp()));
    await settle(tester, 3500);
    await snap(tester, 'c0_header_wide_logo');
    await container.read(showServerLogoProvider.notifier).set(false);
    await settle(tester, 800);
    await snap(tester, 'c0_header_app_mark');
    container.read(slimSidebarProvider.notifier).toggle();
    await settle(tester, 800);
    await snap(tester, 'c0_slim_app_mark');
    await container.read(showServerLogoProvider.notifier).set(true);
    await settle(tester, 800);
    await snap(tester, 'c0_slim_wide_logo');
    container.read(slimSidebarProvider.notifier).toggle();
    await settle(tester, 800);
    await tester.tap(find.text('Stromrechnung Dezember 2026'));
    await settle(tester, 3000);

    // Info: „Neue Version hochladen …“ in lesbarer Farbe
    await tester.tap(find.text('Info'));
    await settle(tester, 1500);
    await snap(tester, 'c1_info_dark_server_color');

    await tester.tap(find.text('Inhalt'));
    await settle(tester, 800);
    await tester.tap(find.text('Bearbeiten'));
    await settle(tester, 600);
    await tester.enterText(find.byType(TextField).last, 'Korrigierter Inhalt 12345');
    await settle(tester, 300);
    await snap(tester, 'c2_content_edit');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    expect(find.text('Korrigierter Inhalt 12345'), findsOneWidget);
    expect(find.text('Bearbeiten'), findsOneWidget);

    // Ungespeicherte Änderungen: beim Wechsel nachfragen
    await tester.tap(find.text('Details'));
    await settle(tester, 800);
    final title = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Stromrechnung Dezember 2026');
    await tester.enterText(title, 'Stromrechnung geändert');
    await settle(tester, 300);
    await tester.tap(find.text('Kfz-Versicherung Beitrag 2027'));
    await settle(tester, 800);
    expect(find.text('Ungespeicherte Änderungen'), findsOneWidget);
    await snap(tester, 'c3_unsaved_prompt');
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Verwerfen')));
    await settle(tester, 2500);
    expect(find.text('Ungespeicherte Änderungen'), findsNothing);
    expect(find.text('Stromrechnung geändert'), findsNothing);
    expect(container.read(selectionProvider).ids.length, 1);
    final kfz = container.read(selectionProvider).ids.first;

    // Speichern: Titel ändern, gleiches Dokument erneut anklicken (schließen)
    final t2 = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Kfz-Versicherung Beitrag 2027');
    await tester.enterText(t2, 'Kfz-Versicherung 2027 neu');
    await settle(tester, 300);
    await tester.tap(find.text('Kfz-Versicherung Beitrag 2027').first); // Eintrag in der Liste
    await settle(tester, 800);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Speichern')));
    await settle(tester, 2500);
    expect(container.read(selectionProvider).ids.contains(kfz), isFalse);
    expect(find.text('Kfz-Versicherung 2027 neu'), findsWidgets);

    // Einstellungen: eigene Seiten, Update-Ergebnis im Dialog
    await tester.tap(find.byIcon(Icons.settings_outlined).last);
    await settle(tester, 1000);
    Future<void> page(String label) async {
      await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.text(label)).first);
      await settle(tester, 600);
    }
    await page('Mitteilungen');
    await snap(tester, 'c4_settings_notifications');
    await page('Tastenkürzel');
    expect(find.text('Schnellsuche (systemweit)'), findsOneWidget);
    await snap(tester, 'c5_settings_shortcuts');
    await page('Updates');
    await tester.tap(find.text('Nach Updates suchen'));
    await settle(tester, 6000);
    expect(find.textContaining('Update-Prüfung'), findsOneWidget);
    await snap(tester, 'c6_settings_update_result');

    await config.resetAll();
  });
}
