import 'dart:io';

import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app_info.dart';

/// Update-Prüfung über GitHub-Releases (nur bei öffentlichem Repo möglich).
class UpdateInfo {
  final String latest;
  final String notes;
  final String downloadUrl;
  final int size;
  final String page;
  const UpdateInfo(
    this.latest,
    this.notes,
    this.downloadUrl,
    this.size,
    this.page,
  );
}

List<int> versionTuple(String text) {
  final nums = RegExp(r'\d+')
      .allMatches(text)
      .take(3)
      .map((m) => int.parse(m.group(0)!))
      .toList();
  while (nums.isNotEmpty && nums.length < 3) {
    nums.add(0);
  }
  return nums;
}

bool isNewer(String candidate, String current) {
  final a = versionTuple(candidate), b = versionTuple(current);
  if (a.isEmpty || b.isEmpty) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// GitHub gibt keine Releases heraus – das Repository ist privat.
class UpdatesUnavailable implements Exception {
  const UpdatesUnavailable();
}

class Updater {
  static String get releasesPage =>
      'https://github.com/${AppInfo.repo}/releases/latest';

  static Future<String> currentVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  static String get _asset =>
      Platform.isWindows ? AppInfo.windowsAsset : AppInfo.macAsset;

  /// null = aktuell. Wirft [UpdatesUnavailable], wenn GitHub die Releases
  /// nicht herausgibt (privates Repo), sonst bei Verbindungsfehlern.
  static Future<UpdateInfo?> check() async {
    final current = await currentVersion();
    final Response r;
    try {
      r = await Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        headers: {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'PaperlessDesk-Updater',
        },
      ),
    ).get('https://api.github.com/repos/${AppInfo.repo}/releases/latest');
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) throw const UpdatesUnavailable();
      rethrow;
    }
    final d = r.data as Map;
    final tag = '${d['tag_name'] ?? ''}';
    if (!isNewer(tag, current)) return null;
    final asset = ((d['assets'] as List?) ?? const [])
        .whereType<Map>()
        .where((a) => a['name'] == _asset)
        .firstOrNull;
    if (asset == null) return null;
    return UpdateInfo(
      versionTuple(tag).join('.'),
      '${d['body'] ?? ''}',
      '${asset['browser_download_url']}',
      (asset['size'] as int?) ?? 0,
      '${d['html_url'] ?? releasesPage}',
    );
  }

  /// Lädt das Update und startet die Installation. Danach beendet sich die
  /// App (Windows: stilles Setup startet die App neu; macOS: ein kleines
  /// Skript ersetzt die App nach dem Beenden und öffnet sie wieder).
  static Future<void> install(
    UpdateInfo info, {
    void Function(double)? onProgress,
  }) async {
    final dir = await Directory.systemTemp.createTemp('paperless-desk-update');
    final file = '${dir.path}${Platform.pathSeparator}$_asset';
    await Dio().download(
      info.downloadUrl,
      file,
      onReceiveProgress: (r, t) {
        final total = t > 0 ? t : info.size;
        if (total > 0) onProgress?.call(r / total);
      },
    );

    if (Platform.isWindows) {
      await Process.start(file, [
        '/SILENT',
        '/SUPPRESSMSGBOXES',
        '/NORESTART',
        '/restart=1',
      ], mode: ProcessStartMode.detached);
      exit(0);
    }

    if (Platform.isMacOS) {
      // Laufende App: …/Paperless Desk.app/Contents/MacOS/Paperless Desk
      final exe = Platform.resolvedExecutable;
      final appPath = exe.substring(0, exe.indexOf('.app/') + 4);
      final mount = '${dir.path}/mnt';
      final attach = await Process.run('hdiutil', [
        'attach',
        '-nobrowse',
        '-noautoopen',
        '-mountpoint',
        mount,
        file,
      ]);
      if (attach.exitCode != 0) {
        throw Exception('hdiutil: ${attach.stderr}');
      }
      final newApp = Directory(mount)
          .listSync(recursive: true, followLinks: false)
          .whereType<Directory>()
          .firstWhere(
            (d) => d.path.endsWith('.app'),
            orElse: () => throw Exception('Keine App im DMG'),
          );
      final script =
          '''
#!/bin/bash
while kill -0 $pid 2>/dev/null; do sleep 0.3; done
rm -rf "$appPath"
ditto "${newApp.path}" "$appPath"
xattr -dr com.apple.quarantine "$appPath" 2>/dev/null
hdiutil detach "$mount" -quiet
open "$appPath"
''';
      final sh = File('${dir.path}/update.sh');
      await sh.writeAsString(script);
      await Process.start('/bin/bash', [
        sh.path,
      ], mode: ProcessStartMode.detached);
      exit(0);
    }
  }
}
