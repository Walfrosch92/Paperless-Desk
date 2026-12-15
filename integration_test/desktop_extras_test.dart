// Gezielter Test: Posteingang-Modus, Suchtreffer im PDF, Offline lesen, mehrere Server, Herausziehen.
//   python3 tool/mock_paperless/server.py 8765 &
//   flutter test integration_test/desktop_extras_test.dart -d macos
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paperless_desk/app.dart';
import 'package:window_manager/legacy.dart';
import 'package:paperless_desk/core/state/documents.dart';
import 'package:paperless_desk/core/state/offline.dart';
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
/// Wartet (höchstens 30 s), bis [ok] zutrifft – Netz und Fenster brauchen unterschiedlich lange.
Future<void> waitFor(WidgetTester tester, bool Function() ok) async {
  for (var i = 0; i < 60 && !ok(); i++) {
    await settle(tester, 500);
  }
  await settle(tester, 1500);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Erweiterungen für den Desktop', (tester) async {
    await initializeDateFormatting();
    final config = await ConfigStore.open(test: true);
    await config.resetAll();
    await config.setLanguage('de');
    await config.saveConnection('http://127.0.0.1:8765', 'testtoken');
    final container = ProviderContainer(overrides: [configProvider.overrideWithValue(config)]);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PaperlessDeskApp()));
    await settle(tester, 3500);
    await (await container.read(offlineCacheProvider.future))?.clear();

    // Mit Menüleisten-Symbol: Schließen blendet nur aus, die App läuft weiter.
    await windowManager.close();
    await settle(tester, 1500);
    expect(await windowManager.isVisible(), isFalse);
    await windowManager.show();
    await windowManager.focus();
    await settle(tester, 1500);
    expect(await windowManager.isVisible(), isTrue);

    // Posteingang-Modus
    container.read(sidebarProvider.notifier).select(const InboxItem());
    await settle(tester, 2000);
    await tester.tap(find.byTooltip('Posteingang abarbeiten'));
    await settle(tester, 3500);
    expect(find.text('1 von 3'), findsOneWidget);
    await tester.tap(find.textContaining('Vorschläge übernehmen'));
    await settle(tester, 800);
    await snap(tester, 'd1_inbox_mode');
    await tester.tap(find.textContaining('Erledigt & weiter'));
    await settle(tester, 3000);
    expect(find.text('1 von 2'), findsOneWidget);
    await snap(tester, 'd2_inbox_mode_next');
    await tester.tap(find.byTooltip('Schließen'));
    await settle(tester, 1000);

    // Suchtreffer im PDF
    container.read(sidebarProvider.notifier).select(const AllItem());
    await settle(tester, 1500);
    container.read(searchProvider.notifier).set('Betrag');
    await settle(tester, 2500);
    await tester.tap(find.text('Stromrechnung Dezember 2026').first);
    await settle(tester, 5000);
    expect(find.textContaining('Treffer 1 von'), findsOneWidget);
    await snap(tester, 'd3_pdf_search_hits');

    // Offline: geöffnetes Dokument wurde gemerkt
    await settle(tester, 2500);
    final cached = await container.read(offlineDocsProvider.future);
    expect(cached.any((d) => d.title == 'Stromrechnung Dezember 2026'), isTrue);
    container.read(searchProvider.notifier).set('');
    container.read(selectionProvider.notifier).clear();
    await settle(tester, 1000);
    await tester.tap(find.byIcon(Icons.settings_outlined).last);
    await settle(tester, 1000);
    await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Offline')).first);
    await settle(tester, 800);
    await snap(tester, 'd4_offline_settings');
    await tester.tap(find.text('Offline-Dokumente anzeigen'));
    await settle(tester, 3000);
    expect(find.text('Offline – nur lesen'), findsOneWidget);
    await snap(tester, 'd5_offline_screen');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester, 800);
    await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.byIcon(Icons.close)).first);
    await settle(tester, 800);

    // Mehrere Server: zweiten hinzufügen, wechseln, zurück
    await tester.tap(find.text('127.0.0.1:8765'));
    await settle(tester, 800);
    await snap(tester, 'd6_server_menu');
    await tester.tap(find.text('Server hinzufügen …'));
    await settle(tester, 800);
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).at(0), 'http://127.0.0.1:8766');
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).at(1), 'testtoken');
    await tester.tap(find.text('Hinzufügen & wechseln'));
    await waitFor(tester, () => config.serverUrl == 'http://127.0.0.1:8766');
    expect(config.serverUrl, 'http://127.0.0.1:8766');
    expect(config.otherServers, ['http://127.0.0.1:8765']);
    expect(find.text('127.0.0.1:8766'), findsOneWidget);
    await tester.tap(find.text('127.0.0.1:8766'));
    await settle(tester, 800);
    await tester.tap(find.text('127.0.0.1:8765'));
    await settle(tester, 600);
    await tester.tap(find.text('Zu diesem Server wechseln'));
    await waitFor(tester, () => config.serverUrl == 'http://127.0.0.1:8765');
    expect(config.serverUrl, 'http://127.0.0.1:8765');
    expect(config.otherServers, ['http://127.0.0.1:8766']);
    await snap(tester, 'd7_switched_back');

    await (await container.read(offlineCacheProvider.future))?.clear();
    await config.resetAll();
  });
}
