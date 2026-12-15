import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart';

import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../state/session.dart';
import '../state/upload_queue.dart';

class TrayEnabledNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(configProvider).showTray;
  Future<void> set(bool v) async {
    await ref.read(configProvider).setShowTray(v);
    state = v;
  }
}

final trayEnabledProvider = NotifierProvider<TrayEnabledNotifier, bool>(TrayEnabledNotifier.new);

/// Symbol in der Menüleiste (macOS – Dateien darauf ziehen lädt sie hoch) bzw.
/// im Infobereich der Taskleiste (Windows). Beides nativ über den Kanal
/// „paperless_desk/tray“ (AppDelegate.swift bzw. flutter_window.cpp).
/// Menü: Hochladen, Scannen, Schnellsuche, Upload-Status, Öffnen, Beenden.
class DeskTray extends ConsumerStatefulWidget {
  final Widget child;
  final VoidCallback onUpload;
  final VoidCallback onScan;
  final VoidCallback onQuickSearch;
  const DeskTray({
    super.key,
    required this.child,
    required this.onUpload,
    required this.onScan,
    required this.onQuickSearch,
  });

  @override
  ConsumerState<DeskTray> createState() => _DeskTrayState();
}

class _DeskTrayState extends ConsumerState<DeskTray> with WindowListener {
  static const _channel = MethodChannel('paperless_desk/tray');
  static bool get _supported => Platform.isMacOS || Platform.isWindows;
  bool _shown = false;
  String _lastKey = '';

  @override
  void initState() {
    super.initState();
    if (_supported) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'menu') _pick('${call.arguments}');
      });
    }
    if (_supported) windowManager.addListener(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  /// Mit Symbol schließt das X nur das Fenster – die App läuft im Hintergrund
  /// weiter (Menüleiste bzw. Infobereich), bis „Beenden“ gewählt wird.
  Future<void> _keepRunning(bool v) async {
    try {
      await windowManager.setPreventClose(v);
    } catch (_) {}
  }

  @override
  void onWindowClose() {
    if (_shown) {
      windowManager.hide();
    } else {
      windowManager.destroy();
    }
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    if (_supported) windowManager.removeListener(this);
    _hide();
    super.dispose();
  }

  Future<void> _front() async {
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }

  Future<void> _pick(String id) async {
    await _front();
    switch (id) {
      case 'upload':
        widget.onUpload();
      case 'scan':
        widget.onScan();
      case 'search':
        widget.onQuickSearch();
      case 'quit':
        exit(0);
    }
  }

  Map<String, Object> _labels() {
    final s = context.s;
    final active = ref.read(uploadQueueProvider).where((u) => !u.finished).length;
    return {
      'upload': s.trayUpload,
      'scan': s.trayScan,
      'search': s.traySearch,
      'open': s.trayOpen,
      'quit': s.trayQuit,
      'status': active == 0 ? s.trayNoUploads : s.trayUploads(active),
      'active': active,
    };
  }

  Future<void> _sync() async {
    if (!mounted || !_supported) return;
    final on = ref.read(trayEnabledProvider);
    if (!on) return _hide();
    final l = _labels();
    final key = l.toString();
    if (_shown && key == _lastKey) return;
    _lastKey = key;
    try {
      final first = !_shown;
      await _channel.invokeMethod(_shown ? 'update' : 'show', l);
      _shown = true;
      if (first) await _keepRunning(true);
    } catch (_) {
      // Kein Infobereich verfügbar – still ignorieren.
    }
  }

  Future<void> _hide() async {
    if (!_shown) return;
    _shown = false;
    _lastKey = '';
    await _keepRunning(false);
    try {
      await _channel.invokeMethod('hide');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(uploadQueueProvider, (_, _) => _sync());
    ref.listen(trayEnabledProvider, (_, _) => _sync());
    ref.listen(appSettingsProvider, (_, _) => WidgetsBinding.instance.addPostFrameCallback((_) => _sync()));
    return widget.child;
  }
}
