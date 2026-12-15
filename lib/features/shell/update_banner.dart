import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/state/session.dart';
import '../../core/update/updater.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';

/// Verfügbares Update (null = keins bekannt).
class UpdateNotifier extends Notifier<UpdateInfo?> {
  @override
  UpdateInfo? build() => null;
  void set(UpdateInfo? i) => state = i;

  /// Beim Start im Hintergrund prüfen (wenn eingeschaltet).
  Future<void> checkInBackground() async {
    final config = ref.read(configProvider);
    if (!config.autoUpdateCheck) return;
    try {
      final info = await Updater.check();
      if (info != null && info.latest != config.skippedVersion) state = info;
    } catch (_) {
      // offline o. Ä. – still ignorieren
    }
  }
}

final updateProvider = NotifierProvider<UpdateNotifier, UpdateInfo?>(
  UpdateNotifier.new,
);

/// Neue Paperless-ngx-Version auf dem Server verfügbar (nur für Admins,
/// wie in der Weboberfläche). null = nichts anzuzeigen.
class ServerUpdateNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final client = ref.watch(clientProvider);
    if (!client.info.isAdmin) return null;
    final r = await client.remoteVersion();
    if (r == null || !r.$2 || r.$1.isEmpty) return null;
    if (ref.read(configProvider).dismissedServerVersion == r.$1) return null;
    return r.$1;
  }

  Future<void> dismiss() async {
    final v = state.value;
    if (v != null) await ref.read(configProvider).setDismissedServerVersion(v);
    state = const AsyncData(null);
  }
}

final serverUpdateProvider =
    AsyncNotifierProvider<ServerUpdateNotifier, String?>(ServerUpdateNotifier.new);

class ServerUpdateBanner extends ConsumerWidget {
  const ServerUpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(serverUpdateProvider).value;
    if (v == null) return const SizedBox.shrink();
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    final fg = scheme.onSecondaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Material(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(kRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadius),
          onTap: () => launchUrl(
              Uri.parse('https://github.com/paperless-ngx/paperless-ngx/releases')),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
            child: Row(children: [
              Icon(Icons.dns_outlined, size: 18, color: fg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.paperlessUpdate(v),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: fg)),
              ),
              IconButton(
                tooltip: s.close,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close, size: 16, color: fg),
                onPressed: () => ref.read(serverUpdateProvider.notifier).dismiss(),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(updateProvider);
    if (info == null) return const SizedBox.shrink();
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Material(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(kRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadius),
          onTap: () => showUpdateDialog(context, info),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Icon(
                  Icons.system_update_alt,
                  size: 20,
                  color: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.updateAvailable(info.latest),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) =>
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(info: info),
    );

class _UpdateDialog extends ConsumerStatefulWidget {
  final UpdateInfo info;
  const _UpdateDialog({required this.info});

  @override
  ConsumerState<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<_UpdateDialog> {
  double? _progress;
  bool _running = false;
  String? _error;

  Future<void> _install() async {
    setState(() {
      _running = true;
      _error = null;
      _progress = 0;
    });
    try {
      await Updater.install(
        widget.info,
        onProgress: (p) => mounted ? setState(() => _progress = p) : null,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _running = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    return AlertDialog(
      title: Text(s.updateAvailable(widget.info.latest)),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.info.notes.trim().isNotEmpty) ...[
              Text(s.whatsNew, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: surfaces.sidebar,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    widget.info.notes,
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_running) ...[
              LinearProgressIndicator(value: _progress),
              const SizedBox(height: 6),
              Text(
                s.updateInstalling,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (_error != null)
              Text(
                '${s.updateFailed}\n$_error',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
      actions: _running
          ? const []
          : [
              TextButton(
                onPressed: () async {
                  await ref
                      .read(configProvider)
                      .setSkippedVersion(widget.info.latest);
                  ref.read(updateProvider.notifier).set(null);
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(s.skipVersion),
              ),
              TextButton(
                onPressed: () => launchUrl(Uri.parse(widget.info.page)),
                child: Text(s.releasePage),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(s.later),
              ),
              FilledButton(onPressed: _install, child: Text(s.installNow)),
            ],
    );
  }
}
