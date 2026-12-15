import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_info.dart';

/// Zugangsdaten und Einstellungen.
///
/// Der API-Token liegt
///  • unter Windows verschlüsselt (DPAPI) über flutter_secure_storage,
///  • unter macOS in einer nur für den Benutzer lesbaren Datei (0600) im
///    Ordner „Application Support“. Grund: Die App ist nicht mit einem
///    Apple-Zertifikat signiert – der Schlüsselbund würde nach jedem Update
///    erneut nach dem Passwort fragen. Mit Developer-ID-Signatur → auf den
///    Schlüsselbund umstellen (nur [_TokenStore] tauschen).
class ConfigStore {
  ConfigStore._(this._prefs, this._tokens, this._test);

  final SharedPreferences _prefs;
  final _TokenStore _tokens;
  final bool _test;

  bool get isTest => _test;

  /// [test]: eigener Speicherbereich für die automatischen Tests – sie dürfen
  /// die echten Einstellungen und die Anmeldung nie anfassen.
  static Future<ConfigStore> open({bool test = false}) async {
    if (test) SharedPreferences.setPrefix('flutter.test.');
    final prefs = await SharedPreferences.getInstance();
    final tokens = Platform.isMacOS
        ? _FileTokenStore(test ? 'token-test' : 'token')
        : _SecureTokenStore(test ? 'token-test' : null);
    return ConfigStore._(prefs, tokens, test);
  }

  static const _kServer = 'server_url';
  static const _kLanguage = 'language';
  static const _kTheme = 'theme_mode';
  static const _kAutoUpdate = 'auto_update_check';
  static const _kListWidth = 'list_width';
  static const _kInspector = 'inspector_visible';
  static const _kGrid = 'grid_view';
  static const _kSkippedVersion = 'skipped_version';

  String? get serverUrl => _prefs.getString(_kServer);
  Future<String?> readToken() => _tokens.read();

  Future<void> saveConnection(String serverUrl, String token) async {
    await _prefs.setString(_kServer, serverUrl);
    await _tokens.write(token);
  }

  // --- Weitere Server (zum schnellen Wechseln) ------------------------------

  /// Gespeicherte, gerade nicht aktive Server: Liste von URLs.
  List<String> get otherServers =>
      (_prefs.getStringList('other_servers') ?? const []).toList();

  _TokenStore _tokenFor(String url) {
    final key = 'srv-${base64Url.encode(utf8.encode(url)).replaceAll('=', '')}';
    final name = _test ? 'token-test-$key' : 'token-$key';
    return Platform.isMacOS ? _FileTokenStore(name) : _SecureTokenStore(name);
  }

  Future<void> saveOtherServer(String url, String token) async {
    await _tokenFor(url).write(token);
    final list = otherServers..remove(url);
    await _prefs.setStringList('other_servers', [...list, url]);
  }

  Future<String?> readOtherToken(String url) => _tokenFor(url).read();

  Future<void> removeOtherServer(String url) async {
    await _tokenFor(url).delete();
    await _prefs.setStringList('other_servers', otherServers..remove(url));
  }

  Future<void> clearConnection() async {
    await _prefs.remove(_kServer);
    await _tokens.delete();
  }

  /// Alles löschen (App zurücksetzen).
  Future<void> resetAll() async {
    for (final u in otherServers) {
      await _tokenFor(u).delete();
    }
    await _tokens.delete();
    await _prefs.clear();
  }

  /// 'system', 'de' oder 'en'
  String get language => _prefs.getString(_kLanguage) ?? 'system';
  Future<void> setLanguage(String v) => _prefs.setString(_kLanguage, v);

  /// 'system', 'light' oder 'dark'
  /// Eigenes Logo der Paperless-Weboberfläche anzeigen.
  bool get showServerLogo => _prefs.getBool('show_server_logo') ?? true;
  Future<void> setShowServerLogo(bool v) => _prefs.setBool('show_server_logo', v);

  /// Designfarbe: null = Standard, 'server' = wie Weboberfläche, sonst '#rrggbb'.
  String? get accent => _prefs.getString('accent_color');
  Future<void> setAccent(String? v) =>
      v == null ? _prefs.remove('accent_color') : _prefs.setString('accent_color', v);

  String get theme => _prefs.getString(_kTheme) ?? 'system';
  Future<void> setTheme(String v) => _prefs.setString(_kTheme, v);

  bool get autoUpdateCheck => _prefs.getBool(_kAutoUpdate) ?? true;
  Future<void> setAutoUpdateCheck(bool v) => _prefs.setBool(_kAutoUpdate, v);

  /// Symbol in der Menüleiste (macOS) bzw. im Infobereich der Taskleiste.
  bool get showTray => _prefs.getBool('show_tray') ?? true;
  Future<void> setShowTray(bool v) => _prefs.setBool('show_tray', v);

  /// Zuletzt geöffnete Dokumente für unterwegs speichern.
  bool get offlineEnabled => _prefs.getBool('offline_enabled') ?? true;
  Future<void> setOfflineEnabled(bool v) => _prefs.setBool('offline_enabled', v);

  /// Ausgeblendeter Hinweis auf eine neue Paperless-Server-Version.
  String? get dismissedServerVersion => _prefs.getString('dismissed_server_version');
  Future<void> setDismissedServerVersion(String v) =>
      _prefs.setString('dismissed_server_version', v);

  String? get skippedVersion => _prefs.getString(_kSkippedVersion);
  Future<void> setSkippedVersion(String v) =>
      _prefs.setString(_kSkippedVersion, v);

  double get listWidth => _prefs.getDouble(_kListWidth) ?? 400;
  Future<void> setListWidth(double v) => _prefs.setDouble(_kListWidth, v);

  bool get inspectorVisible => _prefs.getBool(_kInspector) ?? true;
  Future<void> setInspectorVisible(bool v) => _prefs.setBool(_kInspector, v);

  /// Eigene Tastenkürzel als JSON ({aktion: "mod+shift+alt+tastenId"}).
  String? get shortcuts => _prefs.getString('shortcuts');
  Future<void> setShortcuts(String v) => _prefs.setString('shortcuts', v);

  // --- Desktop-Funktionen ---------------------------------------------------

  /// Mitteilung, wenn ein Upload fertig verarbeitet ist.
  bool get notifyDone => _prefs.getBool('notify_done') ?? true;
  Future<void> setNotifyDone(bool v) => _prefs.setBool('notify_done', v);

  /// Überwachter Ordner (null = aus) und was danach mit der Datei passiert.
  String? get watchFolder => _prefs.getString('watch_folder');
  Future<void> setWatchFolder(String? v) =>
      v == null ? _prefs.remove('watch_folder') : _prefs.setString('watch_folder', v);
  String get watchAfter => _prefs.getString('watch_after') ?? 'move'; // move | delete | keep
  Future<void> setWatchAfter(String v) => _prefs.setString('watch_after', v);

  /// Bereits hochgeladene Dateien im überwachten Ordner („Pfad|Änderungszeit“).
  List<String> get watchSeen => _prefs.getStringList('watch_seen') ?? const [];
  Future<void> setWatchSeen(List<String> v) =>
      _prefs.setStringList('watch_seen', v.length > 1000 ? v.sublist(v.length - 1000) : v);

  /// Systemweites Tastenkürzel für die Schnellsuche ('' = aus).
  String get globalHotkey => _prefs.getString('global_hotkey') ?? 'ctrl+alt+KeyP';
  Future<void> setGlobalHotkey(String v) => _prefs.setString('global_hotkey', v);

  bool get slimSidebar => _prefs.getBool('slim_sidebar') ?? false;
  Future<void> setSlimSidebar(bool v) => _prefs.setBool('slim_sidebar', v);

  /// Darstellung der Dokumentliste: list | grid | table.
  String get listStyle =>
      _prefs.getString('list_style') ?? ((_prefs.getBool(_kGrid) ?? false) ? 'grid' : 'list');
  Future<void> setListStyle(String v) => _prefs.setString('list_style', v);

  /// Einstellungen der alten App „Paperless Uploader“ (falls vorhanden):
  /// Server, API-Key und Sprache.
  static Future<({String server, String token, String? language})?>
  readLegacyUploaderConfig() async {
    try {
      final String dir;
      if (Platform.isMacOS) {
        dir =
            '${Platform.environment['HOME']}/Library/Application Support/${AppInfo.legacyConfigDirName}';
      } else if (Platform.isWindows) {
        dir =
            '${Platform.environment['APPDATA']}\\${AppInfo.legacyConfigDirName}';
      } else {
        return null;
      }
      final f = File('$dir${Platform.pathSeparator}config.json');
      if (!await f.exists()) return null;
      final j = jsonDecode(await f.readAsString());
      if (j is! Map) return null;
      final server = (j['server'] ?? '') as String;
      final token = (j['api_key'] ?? '') as String;
      if (server.isEmpty || token.isEmpty) return null;
      return (server: server, token: token, language: j['language'] as String?);
    } catch (_) {
      return null;
    }
  }
}

abstract class _TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

class _SecureTokenStore implements _TokenStore {
  _SecureTokenStore(String? key) : _key = key ?? 'paperless_token';
  final String _key;
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  @override
  Future<void> delete() => _storage.delete(key: _key);
}

class _FileTokenStore implements _TokenStore {
  _FileTokenStore(this._name);
  final String _name;

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File('${dir.path}/$_name');
  }

  @override
  Future<String?> read() async {
    final f = await _file();
    if (!await f.exists()) return null;
    final t = (await f.readAsString()).trim();
    return t.isEmpty ? null : t;
  }

  @override
  Future<void> write(String token) async {
    final f = await _file();
    // Erst leer anlegen und Rechte setzen, dann schreiben – so ist der Token
    // zu keinem Zeitpunkt für andere lesbar.
    await f.writeAsString('');
    await Process.run('chmod', ['600', f.path]);
    await f.writeAsString(token, flush: true);
  }

  @override
  Future<void> delete() async {
    final f = await _file();
    if (await f.exists()) await f.delete();
  }
}
