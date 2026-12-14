import 'dart:io';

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
