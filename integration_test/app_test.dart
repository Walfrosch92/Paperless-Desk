// Durchgang durch die App gegen den Paperless-Simulator
// (tool/mock_paperless/server.py, Port 8765):
//
//   python3 tool/mock_paperless/make_samples.py
//   python3 tool/mock_paperless/server.py 8765 &
//   flutter test integration_test -d macos
//
// Mit SNAPSHOT_DIR=/pfad speichert der Test Bilder der Oberfläche.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:paperless_desk/core/state/documents.dart' show selectionProvider;
import 'package:paperless_desk/core/state/session.dart';
import 'package:paperless_desk/core/state/upload_queue.dart';
import 'package:paperless_desk/core/storage/config_store.dart';
import 'package:paperless_desk/app.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

const server = 'http://127.0.0.1:8765';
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

Future<void> withMod(WidgetTester tester, LogicalKeyboardKey key) async {
  final mod = Platform.isMacOS ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(mod);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(mod);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Einrichtung, Posteingang, Bearbeiten, Upload', (tester) async {
    await initializeDateFormatting();
    final config = await ConfigStore.open(test: true);
    await config.resetAll();
    await config.setLanguage('de');
    final container = ProviderContainer(
        overrides: [configProvider.overrideWithValue(config)]);

    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const PaperlessDeskApp()));
    await settle(tester);

    // --- Einrichtung -------------------------------------------------------
    expect(find.text('Willkommen bei Paperless Desk'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '127.0.0.1:8765/'); // ohne http → https
    await tester.enterText(fields.at(1), 'falsch');
    await snap(tester, '01_setup');
    await tester.tap(find.text('Verbinden'));
    await settle(tester, 2500);
    // https auf einem http-Server → Fehler sichtbar
    expect(find.textContaining('Server'), findsWidgets);

    await tester.enterText(fields.at(0), server);
    await tester.tap(find.text('Verbinden'));
    await settle(tester, 2000);
    expect(find.textContaining('Zugangsdaten ungültig'), findsOneWidget);
    await snap(tester, '02_setup_error');

    // Benutzer + Passwort
    await tester.tap(find.text('Kennwort'));
    await settle(tester, 300);
    final f2 = find.byType(TextField);
    await tester.enterText(f2.at(1), 'michael');
    await tester.enterText(f2.at(2), 'geheim');
    await tester.tap(find.text('Verbinden'));
    await settle(tester, 3500);

    // --- Posteingang -------------------------------------------------------
    expect(find.text('Posteingang'), findsWidgets);
    expect(find.text('Stromrechnung Dezember 2026'), findsOneWidget);
    expect(find.text('Lohnabrechnung November'), findsNothing); // nicht im Posteingang
    await snap(tester, '03_inbox');

    // Dokument öffnen
    await tester.tap(find.text('Stromrechnung Dezember 2026'));
    await settle(tester, 4000);
    expect(find.text('Vorschläge – zum Übernehmen klicken'), findsOneWidget);
    await snap(tester, '04_detail');

    // Vorschlag „Steuer“ übernehmen, Titel ändern, mit ⌘S speichern
    await tester.tap(find.text('Steuer').last);
    await settle(tester, 300);
    final title = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Stromrechnung Dezember 2026');
    await tester.enterText(title, 'Stromrechnung Dezember 2026 (bezahlt)');
    await settle(tester, 300);
    await snap(tester, '05_dirty');
    await tester.tap(find.textContaining('Speichern'));
    await settle(tester, 2000);
    expect(find.text('Stromrechnung Dezember 2026 (bezahlt)'), findsWidgets);

    // Posteingang erledigt (Taste E) → verschwindet aus der Liste
    await tester.tap(find.text('Kfz-Versicherung Beitrag 2027'));
    await settle(tester, 1500);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await settle(tester, 2500);
    expect(find.text('Kfz-Versicherung Beitrag 2027'), findsNothing);

    // --- Alle Dokumente, Mehrfachauswahl ----------------------------------
    await tester.tap(find.text('Alle Dokumente'));
    await settle(tester, 2500);
    expect(find.text('Lohnabrechnung November'), findsOneWidget);
    await tester.tap(find.text('Lohnabrechnung November'));
    await settle(tester, 1500);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(find.text('Steuerbescheid 2025'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await settle(tester, 1500);
    expect(find.textContaining('Dokumente ausgewählt'), findsOneWidget);
    await snap(tester, '06_bulk');

    // --- Rasteransicht -----------------------------------------------------
    Future<void> style(String name) async {
      await tester.tap(find.byTooltip('Darstellung'));
      await settle(tester, 400);
      await tester.tap(find.text(name).last);
      await settle(tester, 800);
    }
    await style('Rasteransicht');
    await tester.tap(find.text('Lohnabrechnung November').first);
    await settle(tester, 2500);
    await snap(tester, '07_grid');
    await style('Tabelle');
    await tester.tap(find.text('Lohnabrechnung November').first);
    await settle(tester, 1500);
    await snap(tester, '41_table');
    await style('Listenansicht');

    // --- Befehlspalette ----------------------------------------------------
    await withMod(tester, LogicalKeyboardKey.keyK);
    await settle(tester, 500);
    await tester.enterText(find.byType(TextField).last, 'Steuer');
    await settle(tester, 1500);
    expect(find.text('BEFEHLE'), findsOneWidget);
    await snap(tester, '08_palette');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, 2500);

    // --- Volltextsuche ----------------------------------------------------
    await tester.tap(find.text('Alle Dokumente').first);
    await settle(tester, 1500);
    await tester.enterText(find.byType(TextField).first, 'Rechnung');
    await settle(tester, 2500);
    await snap(tester, '09_search');

    // --- Upload ------------------------------------------------------------
    final dir = Directory.systemTemp.createTempSync('paperless-desk-test');
    final f = File('${dir.path}/neuer_scan.pdf')
      ..writeAsBytesSync(File('${Platform.environment['MOCK_DIR'] ?? ''}/files/1.pdf').existsSync()
          ? File('${Platform.environment['MOCK_DIR']}/files/1.pdf').readAsBytesSync()
          : List<int>.filled(2000, 32));
    final dup = File('${dir.path}/duplicate.pdf')..writeAsBytesSync(f.readAsBytesSync());
    container.read(uploadQueueProvider.notifier).add([f.path, dup.path]);
    await settle(tester, 1200);
    await snap(tester, '10_uploading');
    // Nach der Verarbeitung wird die Bearbeitung angeboten
    for (var i = 0; i < 40 && find.textContaining('fertig verarbeitet').evaluate().isEmpty; i++) {
      await settle(tester, 250);
    }
    await settle(tester, 800); // Snackbar fertig eingeblendet
    expect(find.textContaining('fertig verarbeitet'), findsOneWidget);
    await snap(tester, '46_upload_ready');
    final newId = container.read(uploadQueueProvider).first.documentId;
    await tester.tap(find.descendant(of: find.byType(SnackBarAction), matching: find.text('Bearbeiten')));
    await settle(tester, 2500);
    expect(container.read(selectionProvider).ids, {newId});
    await settle(tester, 4000);
    final q = container.read(uploadQueueProvider);
    expect(q.first.phase, UploadPhase.done);
    expect(q.last.phase, UploadPhase.failed);
    expect(q.last.message, contains('duplicate'));
    await tester.tap(find.textContaining('fehlgeschlagen'));
    await settle(tester, 800);
    await snap(tester, '11_upload_list');
    await tester.tap(find.text('Schließen'));
    await settle(tester, 500);

    // --- KI: Archiv fragen ------------------------------------------------
    await tester.tap(find.text('Archiv fragen'));
    await settle(tester, 1000);
    await snap(tester, '15_chat_empty');
    await tester.tap(find.text('Wie hoch war meine letzte Stromrechnung?'));
    await settle(tester, 4000);
    expect(find.textContaining('84,20 EUR', findRichText: true), findsOneWidget);
    expect(find.text('QUELLEN'), findsOneWidget);
    await snap(tester, '16_chat_answer');
    // Quelle öffnen → Dokument in „Alle Dokumente“
    await tester.tap(find.text('Kontoauszug 11/2026').last);
    await settle(tester, 3000);
    expect(find.text('Alle Dokumente'), findsWidgets);

    // --- KI: Dokument fragen (Inspektor) + KI-Vorschläge -------------------
    await tester.tap(find.text('Stromrechnung Dezember 2026 (bezahlt)').first);
    await settle(tester, 2500);
    await tester.tap(find.text('KI fragen'));
    await settle(tester, 2500);
    expect(find.text('Energie'), findsOneWidget);
    await snap(tester, '17_ai_suggestions');
    await tester.tap(find.text('Energie'));
    await settle(tester, 1500);
    await tester.tap(find.text('KI'));
    await settle(tester, 800);
    await tester.tap(find.text('Fasse das Dokument kurz zusammen.'));
    await settle(tester, 3500);
    expect(find.textContaining('keine', findRichText: true), findsWidgets);
    await snap(tester, '18_doc_chat');
    await tester.tap(find.text('Details'));
    await settle(tester, 500);
    await tester.tap(find.text('Verwerfen'));
    await settle(tester, 500);

    // --- Filter + als Ansicht sichern --------------------------------------
    await tester.tap(find.text('Alle Dokumente').first);
    await settle(tester, 2000);
    await tester.tap(find.text('Filter'));
    await settle(tester, 600);
    await tester.tap(find.text('Korrespondent ist …'));
    await settle(tester, 800);
    await tester.tap(find.text('Sparkasse').last);
    await tester.tap(find.widgetWithText(FilledButton, 'Anwenden'));
    await settle(tester, 2500);
    expect(find.text('Kontoauszug 11/2026'), findsOneWidget);
    expect(find.text('Lohnabrechnung November'), findsNothing);
    expect(find.text('Korrespondent ist: Sparkasse'), findsOneWidget);
    await snap(tester, '19_filter');
    await tester.tap(find.text('Als Ansicht speichern …'));
    await settle(tester, 600);
    await tester.enterText(find.byType(TextField).last, 'Sparkasse-Test');
    await settle(tester, 300);
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 2500);
    expect(find.text('Sparkasse-Test'), findsWidgets);
    expect(find.text('Korrespondent ist: Sparkasse'), findsOneWidget);
    expect(find.text('Als Ansicht speichern …'), findsNothing); // Ansicht = Filter

    // --- Verwaltung: Tag anlegen und löschen -------------------------------
    await tester.tap(find.text('Verwaltung'));
    await settle(tester, 1200);
    await snap(tester, '20_manage');
    await tester.tap(find.text('Neuer Tag'));
    await settle(tester, 600);
    await tester.enterText(find.byType(TextField).last, 'Urlaub');
    await settle(tester, 300);
    await snap(tester, '21_tag_editor');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 2000);
    expect(find.text('Urlaub'), findsWidgets);
    await tester.tap(find.text('Urlaub').last);
    await settle(tester, 600);
    await tester.tap(find.widgetWithText(TextButton, 'Löschen'));
    await settle(tester, 600);
    await tester.tap(find.widgetWithText(FilledButton, 'Löschen'));
    await settle(tester, 2000);
    expect(find.text('Urlaub'), findsNothing);

    // --- Papierkorb --------------------------------------------------------
    await tester.tap(find.text('Alle Dokumente').first);
    await settle(tester, 2000);
    await tester.tap(find.text('Steuerbescheid 2025'));
    await settle(tester, 1500);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(tester, 600);
    await tester.tap(find.widgetWithText(FilledButton, 'Löschen'));
    await settle(tester, 2000);
    expect(find.text('Steuerbescheid 2025'), findsNothing);
    await tester.tap(find.text('Papierkorb'));
    await settle(tester, 1500);
    expect(find.text('Steuerbescheid 2025'), findsOneWidget);
    await snap(tester, '22_trash');
    await tester.tap(find.byTooltip('Wiederherstellen').first);
    await settle(tester, 2000);
    expect(find.text('Der Papierkorb ist leer'), findsOneWidget);

    // --- Info-Tab, Seiten bearbeiten ---------------------------------------
    await tester.tap(find.text('Alle Dokumente').first);
    await settle(tester, 2000);
    await tester.tap(find.text('Stromrechnung Dezember 2026 (bezahlt)').first);
    await settle(tester, 2500);
    await tester.tap(find.text('Info'));
    await settle(tester, 1500);
    expect(find.text('VERLAUF'), findsOneWidget);
    expect(find.text('VERSIONEN'), findsOneWidget);
    await snap(tester, '23_info');
    await tester.tap(find.byTooltip('Mehr').first);
    await settle(tester, 500);
    await tester.tap(find.text('Seiten bearbeiten …'));
    await settle(tester, 3000);
    await tester.tap(find.byTooltip('Nach rechts drehen').first);
    await settle(tester, 500);
    await snap(tester, '24_pages');
    await tester.tap(find.widgetWithText(FilledButton, 'Anwenden'));
    await settle(tester, 4500);
    expect(find.text('Fertig verarbeitet'), findsOneWidget);
    await tester.tap(find.text('Details'));
    await settle(tester, 500);

    // --- Freigabelink, E-Mail, Berechtigungen ------------------------------
    Future<void> more(String entry) async {
      await tester.tap(find.byTooltip('Mehr').last);
      await settle(tester, 500);
      await tester.tap(find.text(entry));
      await settle(tester, 1200);
    }

    await more('Linkfreigaben …');
    expect(find.text('Noch keine Linkfreigaben'), findsOneWidget);
    await tester.tap(find.text('Link erstellen'));
    await settle(tester, 1500);
    expect(find.textContaining('/share/'), findsOneWidget);
    await snap(tester, '25_share');
    await tester.tap(find.text('Schließen'));
    await settle(tester, 600);

    await more('Per E-Mail senden …');
    await tester.enterText(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).first,
        'anna@example.com');
    await settle(tester, 400);
    await snap(tester, '26_email');
    await tester.tap(find.widgetWithText(FilledButton, 'Senden'));
    await settle(tester, 1500);
    expect(find.text('E-Mail gesendet'), findsOneWidget);

    await more('Berechtigungen …');
    await tester.tap(find.text('Hinzufügen').first);
    await settle(tester, 600);
    await tester.tap(find.text('Anna Muster (anna)').last);
    await settle(tester, 600);
    await snap(tester, '27_permissions');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    expect(find.text('Berechtigungen gespeichert'), findsOneWidget);

    // --- Übersicht, Aufgaben, Protokolle -----------------------------------
    await tester.tap(find.text('Startseite'));
    await settle(tester, 3000);
    expect(find.text('Zuletzt hinzugefügt'), findsOneWidget);
    expect(find.text('Dateitypen'), findsOneWidget);
    await snap(tester, '28_dashboard');
    // Ansichten anordnen (gespeichert in den UI-Einstellungen)
    await tester.tap(find.byTooltip('Ansichten anordnen').last);
    await settle(tester, 800);
    await snap(tester, '42_reorder');
    await tester.drag(find.byIcon(Icons.drag_handle).last, const Offset(0, -60));
    await settle(tester, 600);
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    await tester.tap(find.text('Aufgaben').first);
    await settle(tester, 2000);
    expect(find.text('kaputt.pdf'), findsOneWidget);
    await snap(tester, '29_tasks');
    await tester.tap(find.text('Alle als gelesen markieren'));
    await settle(tester, 1500);
    expect(find.text('Alle als gelesen markieren'), findsNothing);
    await tester.tap(find.text('Protokolle'));
    await settle(tester, 2000);
    expect(find.textContaining('ConsumerError'), findsOneWidget);
    await snap(tester, '30_logs');

    // --- Administration (Superuser) ----------------------------------------
    await tester.tap(find.text('Administration'));
    await settle(tester, 2000);
    expect(find.text('Rechnungen taggen'), findsOneWidget);
    await snap(tester, '31_admin_workflows');
    await tester.tap(find.text('Rechnungen taggen'));
    await settle(tester, 1000);
    expect(find.text('Arbeitsablauf bearbeiten'), findsOneWidget);
    await snap(tester, '32_workflow_editor');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    expect(find.text('Arbeitsablauf bearbeiten'), findsNothing);
    await tester.tap(find.text('E-Mail').first);
    await settle(tester, 1500);
    expect(find.text('Rechnungen per Mail'), findsOneWidget);
    await snap(tester, '33_admin_mail');
    // OAuth-Konto verbinden (Server bietet Gmail an)
    expect(find.text('Gmail verbinden'), findsOneWidget);
    // Verarbeitete E-Mails einer Regel
    await tester.tap(find.byTooltip('Verarbeitete E-Mails').first);
    await settle(tester, 1500);
    expect(find.text('Ihre Rechnung Dezember'), findsOneWidget);
    expect(find.textContaining('Unsupported mime type'), findsOneWidget);
    await tester.tap(find.text('Vertragsunterlagen'));
    await settle(tester, 400);
    await snap(tester, '47_processed_mail');
    await tester.tap(find.text('Ausgewählte löschen'));
    await settle(tester, 1500);
    expect(find.text('Vertragsunterlagen'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Schließen'));
    await settle(tester, 600);
    await tester.tap(find.text('Benutzer & Gruppen'));
    await settle(tester, 1500);
    expect(find.text('Anna Muster (anna)'), findsOneWidget);
    await tester.tap(find.text('Neuer Benutzer'));
    await settle(tester, 800);
    final userFields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(userFields.at(0), 'tester');
    await tester.enterText(userFields.at(4), 'geheim123');
    await settle(tester, 400);
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    expect(find.text('tester'), findsOneWidget);
    await snap(tester, '34_admin_users');
    // Globale Rechte: Matrix mit geerbten Rechten aus der Gruppe
    await tester.tap(find.text('Anna Muster (anna)'));
    await settle(tester, 1000);
    expect(find.text('Gespeicherte Ansicht'), findsOneWidget);
    await snap(tester, '43_user_permissions');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    // Systemstatus
    await tester.tap(find.text('System'));
    await settle(tester, 2000);
    expect(find.text('Integritätsprüfung'), findsOneWidget);
    await snap(tester, '44_system');
    await tester.tap(find.byTooltip('Jetzt ausführen').last);
    await settle(tester, 1200);
    expect(find.textContaining('Aufgabe gestartet'), findsOneWidget);
    // Anwendungskonfiguration
    await tester.tap(find.text('Konfiguration'));
    await settle(tester, 2000);
    expect(find.text('OCR-Einstellungen'), findsOneWidget);
    await snap(tester, '48_app_config');
    // Zusatzfelder verwalten
    await tester.tap(find.text('Verwaltung').first);
    await settle(tester, 1500);
    await tester.tap(find.text('Zusatzfelder'));
    await settle(tester, 1500);
    expect(find.text('Betrag'), findsWidgets);
    await tester.tap(find.text('Neues Zusatzfeld'));
    await settle(tester, 800);
    await tester.enterText(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).first, 'Vertragsnummer');
    await settle(tester, 400);
    await snap(tester, '49_custom_field');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    expect(find.text('Vertragsnummer'), findsOneWidget);
    await snap(tester, '50_custom_fields');
    // Schmale Seitenleiste
    await tester.tap(find.byTooltip('Seitenleiste verkleinern'));
    await settle(tester, 1200);
    await snap(tester, '45_slim_sidebar');
    await tester.tap(find.byTooltip('Seitenleiste erweitern'));
    await settle(tester, 1000);

    // --- Dunkel + Einstellungen --------------------------------------------
    await container.read(appSettingsProvider.notifier).setTheme('dark');
    await tester.tap(find.text('Posteingang').first);
    await settle(tester, 2000);
    await tester.tap(find.text('Arztrechnung Dr. Weber'));
    await settle(tester, 3500);
    await snap(tester, '12_dark');
    await withMod(tester, LogicalKeyboardKey.comma);
    await settle(tester, 1000);
    await snap(tester, '13_settings');
    // Desktop-Funktionen
    await tester.scrollUntilVisible(find.text('Ordner überwachen'), 200,
        scrollable: find.descendant(of: find.byType(Dialog), matching: find.byType(Scrollable)).first);
    await settle(tester, 400);
    expect(find.text('Ordner überwachen'), findsOneWidget);
    await snap(tester, '51_desktop_settings');
    // Eigenes Profil
    await tester.scrollUntilVisible(find.text('Profil bearbeiten …'), -200,
        scrollable: find.descendant(of: find.byType(Dialog), matching: find.byType(Scrollable)).first);
    await settle(tester, 300);
    await tester.tap(find.text('Profil bearbeiten …'));
    await settle(tester, 1500);
    expect(find.text('michael@example.org'), findsOneWidget);
    await snap(tester, '52_profile');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
    await settle(tester, 1500);
    // Designfarbe wie Weboberfläche (Mock: Blau), Logo-Schalter sichtbar
    await tester.ensureVisible(find.text('Wie Weboberfläche'));
    await settle(tester, 300);
    await tester.tap(find.text('Wie Weboberfläche'));
    await settle(tester, 1000);
    expect(find.text('Logo der Weboberfläche anzeigen'), findsOneWidget);
    await snap(tester, '37_theme_color_server');
    await tester.ensureVisible(find.text('Eigene Farbe'));
    await settle(tester, 300);
    await tester.tap(find.text('Eigene Farbe'));
    await settle(tester, 800);
    await snap(tester, '38_theme_color_custom');
    await tester.ensureVisible(find.text('Standard').last);
    await settle(tester, 300);
    await tester.tap(find.text('Standard').last);
    await settle(tester, 800);
    // Kürzel anpassen: „Aus Posteingang“ auf D legen, dann alles zurück
    final scEntry = find.descendant(of: find.byType(Dialog), matching: find.text('Aus Posteingang'));
    await tester.ensureVisible(scEntry);
    await settle(tester, 400);
    await tester.tap(scEntry);
    await settle(tester, 600);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await settle(tester, 300);
    await snap(tester, '35_shortcut_record');
    await tester.tap(find.widgetWithText(FilledButton, 'Speichern').last);
    await settle(tester, 600);
    expect(find.descendant(of: find.byType(Dialog), matching: find.text('D')), findsOneWidget);
    await snap(tester, '36_shortcuts');
    await tester.tap(find.text('Alle zurücksetzen'));
    await settle(tester, 400);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await container.read(appSettingsProvider.notifier).setTheme('light');
    await settle(tester, 1500);
    await snap(tester, '14_light');
    // Startseite mit eigenem Logo des Servers (hell und dunkel)
    await tester.tap(find.text('Startseite').first);
    await settle(tester, 2500);
    expect(find.text('Büro Muster'), findsOneWidget);
    await snap(tester, '39_dashboard_logo');
    await container.read(appSettingsProvider.notifier).setTheme('dark');
    await settle(tester, 1500);
    await snap(tester, '40_dashboard_dark');
    await container.read(appSettingsProvider.notifier).setTheme('light');
    await settle(tester, 800);

    await config.resetAll();
  });
}
