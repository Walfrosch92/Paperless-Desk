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
  const AppSettings(this.language, this.theme);
}

class AppSettingsNotifier extends Notifier<AppSettings> {
  ConfigStore get _config => ref.read(configProvider);

  @override
  AppSettings build() => AppSettings(_config.language, _config.theme);

  void reload() => state = AppSettings(_config.language, _config.theme);

  Future<void> setLanguage(String v) async {
    await _config.setLanguage(v);
    state = AppSettings(v, state.theme);
  }

  Future<void> setTheme(String v) async {
    await _config.setTheme(v);
    state = AppSettings(state.language, v);
  }
}

final appSettingsProvider = NotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);
