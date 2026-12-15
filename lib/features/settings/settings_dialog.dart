import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../core/state/session.dart';
import '../../core/update/updater.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import '../setup/app_mark.dart';
import '../shell/update_banner.dart';
import 'accent_picker.dart';
import 'desktop_settings.dart';
import 'offline_settings.dart';
import 'profile_dialog.dart';
import '../../l10n/strings_more.dart';
import 'shortcut_settings.dart';

Future<void> showSettings(BuildContext context) =>
    showDialog(context: context, builder: (_) => const _SettingsDialog());

class _SettingsDialog extends ConsumerStatefulWidget {
  const _SettingsDialog();

  @override
  ConsumerState<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<_SettingsDialog> {
  String _version = '';
  bool _checking = false;
  int _page = 0;

  /// Ergebnis der letzten Update-Suche: (Text, istFehler).
  (String, bool)? _updateStatus;

  @override
  void initState() {
    super.initState();
    Updater.currentVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
  }

  Future<void> _checkUpdates() async {
    final s = context.s;
    setState(() => _checking = true);
    try {
      final info = await Updater.check();
      if (!mounted) return;
      if (info == null) {
        setState(() => _updateStatus = (s.upToDate(_version), false));
      } else {
        setState(() => _updateStatus = null);
        ref.read(updateProvider.notifier).set(info);
        await showUpdateDialog(context, info);
      }
    } on UpdatesUnavailable {
      // Ergebnis direkt im Dialog – eine Snackbar läge dahinter im Hauptfenster.
      if (mounted) setState(() => _updateStatus = (s.updatesUnavailable, true));
    } catch (e) {
      if (mounted) setState(() => _updateStatus = (s.updateCheckFailed, true));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final settings = ref.watch(appSettingsProvider);
    final config = ref.watch(configProvider);
    final client = ref.watch(clientProvider);
    final surfaces = Surfaces.of(context);
    final t = Theme.of(context).textTheme;

    Widget section(String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 14),
          child: Text(title, style: t.titleLarge),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kRadius),
            border: Border.all(color: surfaces.hairline),
          ),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, color: surfaces.hairline),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );

    Widget row(String label, Widget trailing, {String? sub}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 13)),
                if (sub != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(sub, style: t.bodySmall),
                  ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );

    final pages = <Widget>[
                  section(s.connection, [
                    row(s.serverAddress, const SizedBox(), sub: client.baseUrl),
                    row(
                      s.signedInAs,
                      const SizedBox(),
                      sub:
                          '${client.info.username ?? '–'} · Paperless-ngx ${client.info.version} · API ${client.info.apiVersion}',
                    ),
                    row(
                      s.aiStatus,
                      const SizedBox(),
                      sub: client.info.aiEnabled ? s.aiOn : s.aiOffShort,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => showProfileDialog(context),
                            icon: const Icon(Icons.person_outline, size: 17),
                            label: Text(s.editProfile),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () async {
                              final ok = await confirm(
                                context,
                                title: s.changeConnection,
                                message: s.changeConnectionMessage,
                                action: s.changeConnection,
                              );
                              if (!ok) return;
                              if (context.mounted) Navigator.pop(context);
                              await ref.read(sessionProvider.notifier).logout();
                            },
                            child: Text(s.changeConnection),
                          ),
                        ],
                      ),
                    ),
                  ]),
                  section(s.appearance, [
                    row(
                      s.language,
                      DropdownButton<String>(
                        value: settings.language,
                        underline: const SizedBox(),
                        items: [
                          DropdownMenuItem(
                            value: 'system',
                            child: Text(s.languageSystem),
                          ),
                          const DropdownMenuItem(
                            value: 'de',
                            child: Text('Deutsch'),
                          ),
                          const DropdownMenuItem(
                            value: 'en',
                            child: Text('English'),
                          ),
                        ],
                        onChanged: (v) => ref
                            .read(appSettingsProvider.notifier)
                            .setLanguage(v ?? 'system'),
                      ),
                    ),
                    row(
                      s.theme,
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: 'system',
                            label: Text(s.themeSystem),
                          ),
                          ButtonSegment(
                            value: 'light',
                            label: Text(s.themeLight),
                          ),
                          ButtonSegment(
                            value: 'dark',
                            label: Text(s.themeDark),
                          ),
                        ],
                        selected: {settings.theme},
                        onSelectionChanged: (v) => ref
                            .read(appSettingsProvider.notifier)
                            .setTheme(v.first),
                      ),
                    ),
                    const AccentPicker(),
                    const ServerLogoSwitch(),
                  ]),
                  section(s.updates, [
                    row(
                      s.autoUpdateCheck,
                      StatefulBuilder(
                        builder: (_, set) => Switch(
                          value: config.autoUpdateCheck,
                          onChanged: (v) async {
                            await config.setAutoUpdateCheck(v);
                            set(() {});
                          },
                        ),
                      ),
                    ),
                    row(
                      s.version(_version),
                      FilledButton.tonal(
                        onPressed: _checking ? null : _checkUpdates,
                        child: _checking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(s.checkForUpdates),
                      ),
                    ),
                    if (_updateStatus case (final msg, final isError))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(isError ? Icons.error_outline : Icons.check_circle_outline,
                              size: 18,
                              color: isError ? Theme.of(context).colorScheme.error : Colors.green.shade600),
                          const SizedBox(width: 10),
                          Expanded(child: Text(msg, style: const TextStyle(fontSize: 12.5))),
                        ]),
                      ),
                  ]),
                  section(s.notifications, [const DesktopSettings(DesktopPart.notifications)]),
                  section(s.watchFolder, [const DesktopSettings(DesktopPart.watchFolder)]),
                  section(s.offline, [const OfflineSettings()]),
                  section(s.shortcuts, [
                    const DesktopSettings(DesktopPart.hotkey),
                    const ShortcutSettings(),
                  ]),
                  section(s.about, [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const AppMark(size: 40),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${AppInfo.name} $_version',
                                  style: t.titleSmall,
                                ),
                                Text(s.aboutText, style: t.bodySmall),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => launchUrl(
                              Uri.parse('https://github.com/${AppInfo.repo}'),
                            ),
                            child: const Text('GitHub'),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => showLicensePage(
                              context: context,
                              applicationName: AppInfo.name,
                              applicationVersion: _version,
                            ),
                            child: Text(s.licenses),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .error,
                            ),
                            onPressed: () async {
                              final ok = await confirm(
                                context,
                                title: s.resetApp,
                                message: s.resetAppMessage,
                                action: s.resetApp,
                                destructive: true,
                              );
                              if (!ok) return;
                              if (context.mounted) Navigator.pop(context);
                              await ref
                                  .read(sessionProvider.notifier)
                                  .resetApp();
                            },
                            child: Text(s.resetApp),
                          ),
                        ],
                      ),
                    ),
                  ]),
    ];
    final nav = <(IconData, String)>[
      (Icons.link, s.connection),
      (Icons.palette_outlined, s.appearance),
      (Icons.system_update_alt, s.updates),
      (Icons.notifications_outlined, s.notifications),
      (Icons.folder_open_outlined, s.watchFolder),
      (Icons.offline_pin_outlined, s.offline),
      (Icons.keyboard_outlined, s.shortcuts),
      (Icons.info_outline, s.about),
    ];

    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860, maxHeight: 640),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Menü links – jede Rubrik eine eigene Seite.
            Container(
              width: 220,
              color: surfaces.sidebar,
              padding: const EdgeInsets.fromLTRB(10, 20, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                    child: Text(s.settings, style: t.titleLarge),
                  ),
                  for (var i = 0; i < nav.length; i++)
                    _NavEntry(
                      icon: nav[i].$1,
                      label: nav[i].$2,
                      selected: _page == i,
                      onTap: () => setState(() => _page = i),
                    ),
                ],
              ),
            ),
            VerticalDivider(width: 1, color: surfaces.hairline),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 8, 8, 0),
                      child: IconButton(
                        tooltip: s.close,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      key: ValueKey(_page),
                      padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                      children: [pages[_page]],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavEntry extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavEntry({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onSecondaryContainer : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(kRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label,
                    style: TextStyle(fontSize: 13.5, color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
