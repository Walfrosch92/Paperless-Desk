// Gezielter Test: Inhalt bearbeiten + lesbare Akzentfarbe (Server-Farbe, dunkel).
//   python3 tool/mock_paperless/server.py 8765 &
//   flutter test integration_test/content_edit_test.dart -d macos
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paperless_desk/app.dart';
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

    await config.resetAll();
  });
}
