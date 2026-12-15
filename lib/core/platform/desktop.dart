import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:window_manager/legacy.dart';

import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/widgets.dart';
import '../api/models.dart';
import '../state/documents.dart';
import '../state/live_status.dart';
import '../state/session.dart';
import '../state/upload_queue.dart';

// ---------------------------------------------------------------------------
// Dokument in eigenem Fenster
// ---------------------------------------------------------------------------

/// Öffnet ein Dokument in einem weiteren Fenster (eigene Flutter-Engine,
/// siehe `runViewerWindow` in main.dart).
Future<void> openDocumentWindow(int id, String title) async {
  final c = await WindowController.create(WindowConfiguration(
    hiddenAtLaunch: false,
    arguments: jsonEncode({'type': 'viewer', 'doc': id, 'title': title}),
  ));
  await c.show();
}

// ---------------------------------------------------------------------------
// Drucken
// ---------------------------------------------------------------------------

Future<void> printDocument(BuildContext context, WidgetRef ref, Document doc) async {
  final s = context.s;
  try {
    final bytes = await ref.read(clientProvider).previewBytes(doc.id);
    Uint8List pdf = bytes;
    if (doc.isImage) {
      final d = pw.Document();
      d.addPage(pw.Page(build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(bytes)))));
      pdf = await d.save();
    }
    await Printing.layoutPdf(onLayout: (_) async => pdf, name: doc.title);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(s, e))));
    }
  }
}

// ---------------------------------------------------------------------------
// Scannen
// ---------------------------------------------------------------------------

const _scanChannel = MethodChannel('paperless_desk/scan');

/// Scannt über den Scanner des Systems und gibt die Dateipfade zurück.
/// macOS: Image Capture (eigenes Fenster), Windows: WIA-Scandialog.
Future<List<String>> scanDocuments(String title) async {
  if (Platform.isMacOS) {
    final r = await _scanChannel.invokeMethod<List<Object?>>('scan', {'title': title});
    return [for (final p in r ?? const []) '$p'];
  }
  if (Platform.isWindows) {
    final dir = await Directory.systemTemp.createTemp('PaperlessDeskScan');
    final out = '${dir.path}\\Scan.png';
    // WIA-Standarddialog: Scanner wählen, Vorschau, Scannen → PNG.
    final script = r'''
$ErrorActionPreference = "Stop"
$d = New-Object -ComObject WIA.CommonDialog
$img = $d.ShowAcquireImage(1, 0, 0, "{B96B3CAF-0728-11D3-9D7B-0000F81EF32E}", $false, $true, $false)
if ($img -ne $null) { $img.SaveFile($args[0]); Write-Output "OK" }
''';
    final r = await Process.run(
      'powershell',
      ['-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-Command', '& {$script} "$out"'],
    );
    if (r.exitCode != 0) throw Exception('${r.stderr}'.trim());
    return File(out).existsSync() ? [out] : const [];
  }
  return const [];
}

// ---------------------------------------------------------------------------
// Mitteilungen
// ---------------------------------------------------------------------------

class DesktopNotifications {
  DesktopNotifications._();
  static final instance = DesktopNotifications._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  var _nextId = 1;

  /// Klick auf eine Mitteilung → Dokument öffnen.
  void Function(int documentId)? onOpen;

  Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          macOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          windows: WindowsInitializationSettings(
            appName: 'Paperless Desk',
            appUserModelId: 'Walfrosch92.PaperlessDesk',
            guid: '6f1c2b4e-8a3d-4f7e-9b51-2c0d7e9a4f13',
          ),
        ),
        onDidReceiveNotificationResponse: (r) {
          final id = int.tryParse(r.payload ?? '');
          if (id != null) onOpen?.call(id);
        },
      );
      _ready = true;
    } catch (_) {
      // Mitteilungen sind optional.
    }
  }

  Future<void> requestPermission() async {
    if (!Platform.isMacOS) return;
    await _plugin
        .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, sound: true);
  }

  Future<void> show(String title, String body, {int? documentId}) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          macOS: DarwinNotificationDetails(),
          windows: WindowsNotificationDetails(),
        ),
        payload: documentId?.toString(),
      );
    } catch (_) {}
  }
}

// ---------------------------------------------------------------------------
// Einstellungen der Desktop-Funktionen
// ---------------------------------------------------------------------------

class DesktopPrefs {
  final bool notifyDone;
  final String? watchFolder;
  final String watchAfter;
  final String globalHotkey;
  const DesktopPrefs(this.notifyDone, this.watchFolder, this.watchAfter, this.globalHotkey);
}

class DesktopPrefsNotifier extends Notifier<DesktopPrefs> {
  @override
  DesktopPrefs build() {
    final c = ref.read(configProvider);
    return DesktopPrefs(c.notifyDone, c.watchFolder, c.watchAfter, c.globalHotkey);
  }

  Future<void> setNotify(bool v) async {
    await ref.read(configProvider).setNotifyDone(v);
    if (v) await DesktopNotifications.instance.requestPermission();
    ref.invalidateSelf();
  }

  Future<void> setWatchFolder(String? v) async {
    await ref.read(configProvider).setWatchFolder(v);
    ref.invalidateSelf();
  }

  Future<void> setWatchAfter(String v) async {
    await ref.read(configProvider).setWatchAfter(v);
    ref.invalidateSelf();
  }

  Future<void> setHotkey(String v) async {
    await ref.read(configProvider).setGlobalHotkey(v);
    ref.invalidateSelf();
  }
}

final desktopPrefsProvider = NotifierProvider<DesktopPrefsNotifier, DesktopPrefs>(DesktopPrefsNotifier.new);

/// Wählbare systemweite Kürzel ('' = aus). Format: Modifikatoren + Taste.
List<String> get kGlobalHotkeys => [
      '',
      'ctrl+alt+KeyP',
      if (Platform.isMacOS) 'meta+alt+KeyP',
      'ctrl+alt+Space',
      'alt+shift+KeyP',
      'ctrl+shift+Space',
    ];

String hotkeyLabel(String v) {
  if (v.isEmpty) return '–';
  final mac = Platform.isMacOS;
  return v.split('+').map((p) => switch (p) {
        'ctrl' => mac ? '⌃' : 'Strg+',
        'meta' => '⌘',
        'alt' => mac ? '⌥' : 'Alt+',
        'shift' => mac ? '⇧' : 'Shift+',
        'Space' => mac ? 'Space' : 'Leertaste',
        _ => p.replaceFirst('Key', ''),
      }).join();
}

HotKey? _parseHotkey(String v) {
  if (v.isEmpty) return null;
  final parts = v.split('+');
  final key = switch (parts.last) {
    'Space' => PhysicalKeyboardKey.space,
    'KeyP' => PhysicalKeyboardKey.keyP,
    _ => null,
  };
  if (key == null) return null;
  return HotKey(
    identifier: 'paperless_desk_quick_search',
    key: key,
    modifiers: [
      for (final m in parts.take(parts.length - 1))
        switch (m) {
          'ctrl' => HotKeyModifier.control,
          'meta' => HotKeyModifier.meta,
          'alt' => HotKeyModifier.alt,
          _ => HotKeyModifier.shift,
        },
    ],
    scope: HotKeyScope.system,
  );
}

// ---------------------------------------------------------------------------
// Dienste im Hauptfenster
// ---------------------------------------------------------------------------

/// Hängt im Hauptfenster: Mitteilungen bei fertigen Uploads (auch aus anderen
/// Quellen über die Live-Verbindung), Ordnerüberwachung, systemweites
/// Tastenkürzel. [onQuickSearch] öffnet die Suche, [onOpenDocument] ein Dokument.
class DesktopServices extends ConsumerStatefulWidget {
  final Widget child;
  final VoidCallback onQuickSearch;
  final void Function(int id) onOpenDocument;
  const DesktopServices({
    super.key,
    required this.child,
    required this.onQuickSearch,
    required this.onOpenDocument,
  });

  @override
  ConsumerState<DesktopServices> createState() => _DesktopServicesState();
}

class _DesktopServicesState extends ConsumerState<DesktopServices> {
  late final AppLifecycleListener _life;
  bool _foreground = true;
  StreamSubscription<FileSystemEvent>? _watch;
  StreamSubscription<ForeignDocument>? _foreign;
  String? _watching;
  final _pending = <String>{}; // Dateien im Ordner, die gerade geprüft werden
  final _fromFolder = <String>{}; // hochgeladene Dateien aus dem Ordner
  String _hotkey = '';

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onStateChange: (s) => _foreground = s == AppLifecycleState.resumed);
    DesktopNotifications.instance.onOpen = (id) async {
      await _bringToFront();
      widget.onOpenDocument(id);
    };
    DesktopNotifications.instance.init().then((_) {
      if (ref.read(desktopPrefsProvider).notifyDone) DesktopNotifications.instance.requestPermission();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyPrefs(ref.read(desktopPrefsProvider));
      _foreign = ref.read(liveStatusProvider.notifier).foreignDocuments.listen((d) {
        if (_foreground || !ref.read(desktopPrefsProvider).notifyDone) return;
        final s = context.s;
        DesktopNotifications.instance.show(s.notifyTitle, s.docAddedElsewhere(d.name), documentId: d.documentId);
      });
    });
  }

  @override
  void dispose() {
    _life.dispose();
    _watch?.cancel();
    _foreign?.cancel();
    if (_hotkey.isNotEmpty) hotKeyManager.unregisterAll();
    super.dispose();
  }

  Future<void> _bringToFront() async {
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }

  void _applyPrefs(DesktopPrefs p) {
    // Ordner überwachen
    if (p.watchFolder != _watching) {
      _watch?.cancel();
      _watch = null;
      _watching = p.watchFolder;
      final dir = p.watchFolder == null ? null : Directory(p.watchFolder!);
      if (dir != null && dir.existsSync()) {
        _watch = dir.watch().listen((e) {
          if (e.type == FileSystemEvent.create || e.type == FileSystemEvent.move || e.type == FileSystemEvent.modify) {
            _consider(e is FileSystemMoveEvent ? (e.destination ?? e.path) : e.path);
          }
        });
        // Vorhandene Dateien gleich mitnehmen.
        for (final f in dir.listSync().whereType<File>()) {
          _consider(f.path);
        }
      }
    }
    // Systemweites Tastenkürzel
    if (p.globalHotkey != _hotkey) {
      _hotkey = p.globalHotkey;
      () async {
        try {
          await hotKeyManager.unregisterAll();
          final hk = _parseHotkey(_hotkey);
          if (hk != null) {
            await hotKeyManager.register(hk, keyDownHandler: (_) async {
              await _bringToFront();
              widget.onQuickSearch();
            });
          }
        } catch (_) {}
      }();
    }
  }

  bool _ignored(String path) {
    final name = path.split(Platform.pathSeparator).last;
    if (name.startsWith('.') || name.startsWith('~')) return true;
    final lower = name.toLowerCase();
    return lower.endsWith('.tmp') ||
        lower.endsWith('.part') ||
        lower.endsWith('.crdownload') ||
        lower.endsWith('.download') ||
        lower == 'desktop.ini' ||
        lower == 'thumbs.db';
  }

  /// Neue Datei im Ordner: warten, bis sie fertig geschrieben ist, dann hochladen.
  Future<void> _consider(String path) async {
    final folder = _watching;
    if (folder == null || _ignored(path) || _pending.contains(path)) return;
    // Nur direkt im Ordner (nicht im Unterordner „Hochgeladen“).
    if (File(path).parent.path != Directory(folder).path) return;
    _pending.add(path);
    try {
      var last = -1;
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        final f = File(path);
        if (!f.existsSync()) return;
        final len = f.lengthSync();
        if (len > 0 && len == last) break;
        last = len;
      }
      final f = File(path);
      if (!f.existsSync()) return;
      final key = '$path|${f.lastModifiedSync().millisecondsSinceEpoch}';
      final config = ref.read(configProvider);
      if (config.watchSeen.contains(key)) return;
      await config.setWatchSeen([...config.watchSeen, key]);
      _fromFolder.add(path);
      ref.read(uploadQueueProvider.notifier).add([path]);
    } finally {
      _pending.remove(path);
    }
  }

  /// Nach dem Senden: Datei verschieben oder löschen (je nach Einstellung).
  void _afterSent(String path) {
    if (!_fromFolder.remove(path)) return;
    final after = ref.read(desktopPrefsProvider).watchAfter;
    final f = File(path);
    if (!f.existsSync()) return;
    try {
      if (after == 'delete') {
        f.deleteSync();
      } else if (after == 'move') {
        final target = Directory('${f.parent.path}${Platform.pathSeparator}${context.s.uploadedFolderName}');
        target.createSync(recursive: true);
        var dest = '${target.path}${Platform.pathSeparator}${path.split(Platform.pathSeparator).last}';
        if (File(dest).existsSync()) {
          final dot = dest.lastIndexOf('.');
          final stamp = DateTime.now().millisecondsSinceEpoch;
          dest = dot > dest.lastIndexOf(Platform.pathSeparator)
              ? '${dest.substring(0, dot)}-$stamp${dest.substring(dot)}'
              : '$dest-$stamp';
        }
        f.renameSync(dest);
      }
    } catch (_) {}
  }

  void _onQueue(List<UploadItem>? before, List<UploadItem> now) {
    final prev = {for (final i in before ?? const <UploadItem>[]) i.id: i.phase};
    for (final i in now) {
      final was = prev[i.id];
      if (was == i.phase) continue;
      // Datei ist beim Server angekommen.
      if (i.phase == UploadPhase.processing || (i.phase == UploadPhase.done && was != UploadPhase.processing)) {
        _afterSent(i.path);
      }
      // Fertig verarbeitet / fehlgeschlagen, während die App im Hintergrund ist.
      if (!_foreground && ref.read(desktopPrefsProvider).notifyDone) {
        final s = context.s;
        final name = i.meta.title?.trim().isNotEmpty == true ? i.meta.title!.trim() : i.path.split(Platform.pathSeparator).last;
        if (i.phase == UploadPhase.done && i.documentId != null) {
          DesktopNotifications.instance.show(s.notifyTitle, s.notifyBody(name), documentId: i.documentId);
        } else if (i.phase == UploadPhase.failed) {
          DesktopNotifications.instance.show(s.notifyFailedTitle, [name, ?i.message].join(' – '));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(desktopPrefsProvider, (_, p) => _applyPrefs(p));
    ref.listen(uploadQueueProvider, _onQueue);
    ref.watch(liveStatusProvider); // Live-Verbindung aufbauen
    return widget.child;
  }
}

/// Öffnet ein Dokument in der Hauptansicht (für Mitteilungen).
void openDocumentInMain(WidgetRef ref, int id) {
  ref.read(sidebarProvider.notifier).select(const AllItem());
  ref.read(selectionProvider.notifier).only(id);
}
