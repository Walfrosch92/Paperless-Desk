// Gezielter Test: Inhalt bearbeiten + lesbare Akzentfarbe (Server-Farbe, dunkel).
//   python3 tool/mock_paperless/server.py 8765 &
//   flutter test integration_test/readme_shots_test.dart -d macos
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
  // Aufnahmen für das README (Musterdaten vom Test-Server).
  testWidgets('README-Aufnahmen', (tester) async {
    await initializeDateFormatting();
    final config = await ConfigStore.open(test: true);
    await config.resetAll();
    await config.setLanguage('de');
    await config.saveConnection('http://127.0.0.1:8765', 'testtoken');
    final container = ProviderContainer(overrides: [configProvider.overrideWithValue(config)]);
    await container.read(appSettingsProvider.notifier).setTheme('light');

    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PaperlessDeskApp()));
    await settle(tester, 3500);
    container.read(sidebarProvider.notifier).select(const DashboardItem());
    await settle(tester, 2500);
    await snap(tester, 'readme_dashboard');

    container.read(sidebarProvider.notifier).select(const InboxItem());
    await settle(tester, 2000);
    await tester.tap(find.text('Stromrechnung Dezember 2026'));
    await settle(tester, 3000);
    await snap(tester, 'readme_detail');
    container.read(selectionProvider.notifier).clear();

    await tester.tap(find.text('Archiv fragen'));
    await settle(tester, 1000);
    await tester.tap(find.text('Wie hoch war meine letzte Stromrechnung?'));
    await settle(tester, 4000);
    await snap(tester, 'readme_chat');

    await container.read(appSettingsProvider.notifier).setTheme('dark');
    container.read(sidebarProvider.notifier).select(const AllItem());
    await settle(tester, 2000);
    await tester.tap(find.text('Lohnabrechnung November').first);
    await settle(tester, 3000);
    await snap(tester, 'readme_dark');

    await config.resetAll();
  });
}
