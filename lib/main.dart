import 'dart:io';

import 'dart:convert';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/platform/incoming_files.dart';
import 'core/state/session.dart';
import 'core/storage/config_store.dart';

/// [args]: Windows übergibt hier die Dateien aus dem Kontextmenü.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Weiteres Fenster (Dokument in eigenem Fenster)?
  Map<String, dynamic>? window;
  try {
    final c = await WindowController.fromCurrentEngine();
    if (c.arguments.isNotEmpty) window = jsonDecode(c.arguments) as Map<String, dynamic>;
  } catch (_) {}
  if (window?['type'] == 'viewer') {
    await initializeDateFormatting();
    final config = await ConfigStore.open();
    runApp(ProviderScope(
      overrides: [configProvider.overrideWithValue(config)],
      child: ViewerWindowApp(documentId: window!['doc'] as int, title: '${window['title'] ?? ''}'),
    ));
    return;
  }
  IncomingFiles.instance.init(args);
  // Die App läuft ohne Sandbox (wie der Uploader) – Dateidialoge nicht an
  // fehlenden Sandbox-Berechtigungen scheitern lassen.
  if (Platform.isMacOS) await FilePicker.skipEntitlementsChecks();
  await initializeDateFormatting();
  final config = await ConfigStore.open();
  runApp(ProviderScope(
    overrides: [configProvider.overrideWithValue(config)],
    child: const PaperlessDeskApp(),
  ));
}
