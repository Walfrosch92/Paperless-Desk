import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/paperless_client.dart';
import '../../core/app_info.dart';
import '../../core/state/session.dart';
import '../../core/storage/config_store.dart';
import '../../design/theme.dart';
import '../../core/state/offline.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../offline/offline_screen.dart';
import '../shell/server_switcher.dart';
import '../../shared/widgets.dart';
import 'app_mark.dart';

enum _AuthMode { token, password }

/// Einrichtung: Server-Adresse + API-Token oder Benutzername/Passwort.
/// Bietet die Einstellungen der alten App „Paperless Uploader“ an.
class SetupScreen extends ConsumerStatefulWidget {
  final String? initialServer;
  final String? initialError;
  const SetupScreen({super.key, this.initialServer, this.initialError});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  late final _server = TextEditingController(text: widget.initialServer ?? '');
  final _token = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  _AuthMode _mode = _AuthMode.token;
  bool _busy = false;
  bool _showSecret = false;
  late String? _error = widget.initialError;
  ({String server, String token, String? language})? _legacy;

  @override
  void initState() {
    super.initState();
    ConfigStore.readLegacyUploaderConfig().then((l) {
      if (mounted && l != null) setState(() => _legacy = l);
    });
  }

  Future<void> _connect({String? server, String? token}) async {
    final s = context.s;
    final url = normalizeServerUrl(server ?? _server.text);
    if (url.isEmpty) {
      setState(() => _error = s.enterServer);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var t = token;
      if (t == null) {
        if (_mode == _AuthMode.token) {
          t = _token.text.trim();
          if (t.isEmpty) throw const ApiException(ApiErrorKind.unauthorized);
        } else {
          t = await PaperlessClient.obtainToken(
              url, _user.text.trim(), _password.text);
        }
      }
      await ref.read(sessionProvider.notifier).login(url, t);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useLegacy() async {
    final l = _legacy!;
    if (l.language == 'de' || l.language == 'en') {
      await ref.read(appSettingsProvider.notifier).setLanguage(l.language!);
    }
    _server.text = l.server;
    _token.text = l.token;
    setState(() => _mode = _AuthMode.token);
    await _connect(server: l.server, token: l.token);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final t = Theme.of(context).textTheme;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      backgroundColor: surfaces.sidebar,
      body: Stack(children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Container(
              width: 440,
              padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
              decoration: BoxDecoration(
                color: surfaces.list,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: surfaces.hairline),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 30,
                      offset: const Offset(0, 10)),
                ],
              ),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(child: AppMark(size: 56)),
                  const SizedBox(height: 16),
                  Text(s.welcome(AppInfo.name),
                      style: t.titleLarge, textAlign: TextAlign.center),
                  const SizedBox(height: 6),
                  Text(s.welcomeSub,
                      style: t.bodyMedium?.copyWith(color: surfaces.muted),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  if (_legacy != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(children: [
                        Icon(Icons.auto_awesome_outlined, size: 20, color: scheme.accentText),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(s.legacyFound(Uri.tryParse(_legacy!.server)?.host ?? _legacy!.server),
                              style: t.bodyMedium),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                            onPressed: _busy ? null : _useLegacy,
                            child: Text(s.takeOver)),
                      ]),
                    ),
                    const SizedBox(height: 20),
                  ],
                  Text(s.serverAddress, style: t.titleSmall),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _server,
                    autofocus: true,
                    keyboardType: TextInputType.url,
                    autofillHints: const [AutofillHints.url],
                    decoration: const InputDecoration(
                      hintText: 'https://paperless.example.com',
                      prefixIcon: Icon(Icons.dns_outlined, size: 18),
                    ),
                    onSubmitted: (_) => _connect(),
                  ),
                  const SizedBox(height: 18),
                  SegmentedButton<_AuthMode>(
                    segments: [
                      ButtonSegment(
                          value: _AuthMode.token,
                          icon: const Icon(Icons.key_outlined, size: 16),
                          label: Text(s.apiToken)),
                      ButtonSegment(
                          value: _AuthMode.password,
                          icon: const Icon(Icons.person_outline, size: 16),
                          label: Text(s.userPassword)),
                    ],
                    selected: {_mode},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _mode = v.first),
                  ),
                  const SizedBox(height: 12),
                  if (_mode == _AuthMode.token) ...[
                    TextField(
                      controller: _token,
                      obscureText: !_showSecret,
                      decoration: InputDecoration(
                        hintText: s.apiToken,
                        prefixIcon: const Icon(Icons.key_outlined, size: 18),
                        suffixIcon: IconButton(
                          icon: Icon(_showSecret ? Icons.visibility_off : Icons.visibility,
                              size: 18),
                          onPressed: () => setState(() => _showSecret = !_showSecret),
                        ),
                      ),
                      onSubmitted: (_) => _connect(),
                    ),
                    const SizedBox(height: 6),
                    Text(s.tokenHint, style: t.bodySmall),
                  ] else ...[
                    TextField(
                      controller: _user,
                      autofillHints: const [AutofillHints.username],
                      decoration: InputDecoration(
                        hintText: s.username,
                        prefixIcon: const Icon(Icons.person_outline, size: 18),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        hintText: s.password,
                        prefixIcon: const Icon(Icons.lock_outline, size: 18),
                      ),
                      onSubmitted: (_) => _connect(),
                    ),
                    const SizedBox(height: 6),
                    Text(s.passwordHint, style: t.bodySmall),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SelectableText(_error!,
                              style: TextStyle(color: scheme.onErrorContainer, fontSize: 13)),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : () => _connect(),
                    child: _busy
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(s.connect),
                  ),
                ]),
              ),
            ),
          ),
        ),
        Positioned(
          top: kTitlebarInset + 12,
          right: 16,
          child: DropdownButton<String>(
            value: settings.language,
            underline: const SizedBox(),
            borderRadius: BorderRadius.circular(10),
            items: [
              DropdownMenuItem(value: 'system', child: Text(s.languageSystem)),
              const DropdownMenuItem(value: 'de', child: Text('Deutsch')),
              const DropdownMenuItem(value: 'en', child: Text('English')),
            ],
            onChanged: (v) =>
                ref.read(appSettingsProvider.notifier).setLanguage(v ?? 'system'),
          ),
        ),
      ]),
    );
  }
}

/// Server antwortet beim Start nicht.
class ConnectionErrorScreen extends ConsumerWidget {
  final ConnectionFailed state;
  const ConnectionErrorScreen(this.state, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    if (state.error.kind == ApiErrorKind.unauthorized) {
      return SetupScreen(
          initialServer: state.serverUrl, initialError: s.errUnauthorized);
    }
    return Scaffold(
      backgroundColor: Surfaces.of(context).sidebar,
      body: EmptyState(
        icon: Icons.cloud_off_outlined,
        title: s.serverNotReachable,
        message: '${state.serverUrl}\n\n${errorText(s, state.error)}',
        action: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton(
                onPressed: () => ref.read(sessionProvider.notifier).logout(),
                child: Text(s.changeConnection)),
            const SizedBox(width: 10),
            FilledButton(
                onPressed: () => ref.read(sessionProvider.notifier).retry(),
                child: Text(s.retry)),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
            if ((ref.watch(offlineDocsProvider).value ?? const []).isNotEmpty)
              TextButton.icon(
                onPressed: () => showOfflineScreen(context),
                icon: const Icon(Icons.offline_pin_outlined, size: 18),
                label: Text(
                    '${s.offlineDocuments} (${ref.watch(offlineDocsProvider).value!.length})'),
              ),
            for (final u in ref.read(configProvider).otherServers)
              TextButton.icon(
                onPressed: () => switchServer(context, ref, u),
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: Text(serverLabel(u)),
              ),
          ]),
        ]),
      ),
    );
  }
}
