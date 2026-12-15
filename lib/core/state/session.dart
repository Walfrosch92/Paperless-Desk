import 'dart:ui' show Color;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/paperless_client.dart';
import '../storage/config_store.dart';

/// Wird in main() mit der geöffneten Konfiguration überschrieben.
final configProvider = Provider<ConfigStore>(
  (ref) => throw UnimplementedError('configProvider'),
);

sealed class SessionState {
  const SessionState();
}

class NeedsSetup extends SessionState {
  const NeedsSetup();
}

class Connected extends SessionState {
  final PaperlessClient client;
  const Connected(this.client);
}

/// Zugangsdaten vorhanden, aber der Server antwortet nicht (oder lehnt den
/// Token ab).
class ConnectionFailed extends SessionState {
  final String serverUrl;
  final ApiException error;
  const ConnectionFailed(this.serverUrl, this.error);
}

class SessionNotifier extends AsyncNotifier<SessionState> {
  ConfigStore get _config => ref.read(configProvider);

  @override
  Future<SessionState> build() => _restore();

  Future<SessionState> _restore() async {
    final url = _config.serverUrl;
    final token = await _config.readToken();
    if (url == null || token == null) return const NeedsSetup();
    try {
      return Connected(await PaperlessClient.connect(url, token));
    } on ApiException catch (e) {
      return ConnectionFailed(url, e);
    }
  }

  Future<void> retry() async {
    state = const AsyncLoading();
    state = AsyncData(await _restore());
  }

  /// Verbindung prüfen und speichern. Wirft [ApiException].
  Future<void> login(String serverUrl, String token) async {
    final client = await PaperlessClient.connect(serverUrl, token);
    await _config.saveConnection(serverUrl, token);
    state = AsyncData(Connected(client));
  }

  /// Zu einem gespeicherten Server wechseln; der bisherige bleibt in der
  /// Liste. Wirft [ApiException], dann bleibt alles beim Alten.
  Future<void> switchTo(String url) async {
    final token = await _config.readOtherToken(url);
    if (token == null) throw const ApiException(ApiErrorKind.unauthorized);
    final client = await PaperlessClient.connect(url, token);
    final oldUrl = _config.serverUrl;
    final oldToken = await _config.readToken();
    if (oldUrl != null && oldToken != null) await _config.saveOtherServer(oldUrl, oldToken);
    await _config.removeOtherServer(url);
    await _config.saveConnection(url, token);
    state = AsyncData(Connected(client));
  }

  /// Weiteren Server hinzufügen und gleich zu ihm wechseln.
  Future<void> addServer(String url, String token) async {
    final client = await PaperlessClient.connect(url, token);
    final oldUrl = _config.serverUrl;
    final oldToken = await _config.readToken();
    if (oldUrl != null && oldToken != null && oldUrl != url) {
      await _config.saveOtherServer(oldUrl, oldToken);
    }
    await _config.removeOtherServer(url);
    await _config.saveConnection(url, token);
    state = AsyncData(Connected(client));
  }

  Future<void> logout() async {
    await _config.clearConnection();
    state = const AsyncData(NeedsSetup());
  }

  Future<void> resetApp() async {
    await _config.resetAll();
    ref.read(appSettingsProvider.notifier).reload();
    state = const AsyncData(NeedsSetup());
  }
}

final sessionProvider = AsyncNotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

/// Der verbundene Client. Nur innerhalb der Hauptansicht verwenden (dort ist
/// die Sitzung garantiert verbunden).
final clientProvider = Provider<PaperlessClient>((ref) {
  final s = ref.watch(sessionProvider).value;
  if (s is Connected) return s.client;
  throw StateError('Nicht verbunden');
});

// ---------------------------------------------------------------------------
// Sprache und Erscheinungsbild
// ---------------------------------------------------------------------------

class AppSettings {
  final String language; // system | de | en
  final String theme; // system | light | dark
  final String? accent; // null | 'server' | '#rrggbb'
  const AppSettings(this.language, this.theme, [this.accent]);
}

class AppSettingsNotifier extends Notifier<AppSettings> {
  ConfigStore get _config => ref.read(configProvider);

  @override
  AppSettings build() => AppSettings(_config.language, _config.theme, _config.accent);

  void reload() => state = AppSettings(_config.language, _config.theme, _config.accent);

  Future<void> setLanguage(String v) async {
    await _config.setLanguage(v);
    state = AppSettings(v, state.theme, state.accent);
  }

  Future<void> setTheme(String v) async {
    await _config.setTheme(v);
    state = AppSettings(state.language, v, state.accent);
  }

  Future<void> setAccent(String? v) async {
    await _config.setAccent(v);
    state = AppSettings(state.language, state.theme, v);
  }
}

Color? parseHexColor(String? s) {
  if (s == null) return null;
  final h = s.replaceFirst('#', '');
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

String colorToHexString(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Tatsächliche Designfarbe (null = Standardgrün der App).
final accentColorProvider = Provider<Color?>((ref) {
  final a = ref.watch(appSettingsProvider).accent;
  if (a == null) return null;
  if (a == 'server') {
    final s = ref.watch(sessionProvider).value;
    return s is Connected ? parseHexColor(s.client.themeColor) : null;
  }
  return parseHexColor(a);
});

final appSettingsProvider = NotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);
