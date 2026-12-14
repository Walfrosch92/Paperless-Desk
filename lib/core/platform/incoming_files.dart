import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Dateien, die von außen kommen:
///  • macOS: aufs Dock-Symbol gezogen oder „Öffnen mit“ (AppDelegate.swift)
///  • Windows: Rechtsklick → „Zu Paperless hochladen“. Beim Start stehen die
///    Pfade in den Argumenten; läuft die App schon, schickt die neue Instanz
///    sie per WM_COPYDATA an das offene Fenster (windows/runner) und beendet
///    sich.
/// Beides kommt über den Kanal „paperless_desk/files“ an.
class IncomingFiles {
  IncomingFiles._();
  static final instance = IncomingFiles._();

  static const _channel = MethodChannel('paperless_desk/files');

  final _controller = StreamController<List<String>>.broadcast();
  final List<String> _pending = [];
  bool _listening = false;

  /// Neue Dateien (erst nach [takePending] abonnieren).
  Stream<List<String>> get stream => _controller.stream;

  void init(List<String> args) {
    _pending.addAll(args.where(_isFile));
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openFiles') {
        final paths =
            (call.arguments as List?)
                ?.whereType<String>()
                .where(_isFile)
                .toList() ??
            const <String>[];
        if (paths.isEmpty) return null;
        if (_listening) {
          _controller.add(paths);
        } else {
          _pending.addAll(paths);
        }
      }
      return null;
    });
  }

  /// Gesammelte Dateien abholen (beim Öffnen der Hauptansicht) – auch die,
  /// die macOS vor dem Start von Flutter gemeldet hat.
  Future<List<String>> takePending() async {
    _listening = true;
    if (Platform.isMacOS) {
      try {
        final early = await _channel.invokeListMethod<String>('takePending');
        if (early != null) _pending.addAll(early.where(_isFile));
      } on MissingPluginException {
        // Native Seite nicht vorhanden (z. B. Tests).
      }
    }
    final out = List<String>.of(_pending);
    _pending.clear();
    return out;
  }

  static bool _isFile(String p) =>
      p.isNotEmpty && FileSystemEntity.typeSync(p) == FileSystemEntityType.file;
}
