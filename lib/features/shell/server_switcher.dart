import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/paperless_client.dart';
import '../../core/state/documents.dart';
import '../../core/state/session.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/widgets.dart';

/// Gespeicherte Server neu einlesen (nach Wechsel/Hinzufügen/Entfernen).
final otherServersProvider = Provider<List<String>>((ref) {
  ref.watch(sessionProvider);
  return ref.read(configProvider).otherServers;
});

String serverLabel(String url) {
  final u = Uri.tryParse(url);
  if (u == null || u.host.isEmpty) return url;
  return u.hasPort && u.port != 80 && u.port != 443 ? '${u.host}:${u.port}' : u.host;
}

/// Nach einem Wechsel: Auswahl, Suche und Ansicht des alten Servers vergessen.
void _resetViewState(WidgetRef ref) {
  ref.read(selectionProvider.notifier).clear();
  ref.read(searchProvider.notifier).set('');
  ref.read(sidebarProvider.notifier).select(const DashboardItem());
}

Future<void> switchServer(BuildContext context, WidgetRef ref, String url) async {
  final s = context.s;
  try {
    await ref.read(sessionProvider.notifier).switchTo(url);
    _resetViewState(ref);
    ref.invalidate(otherServersProvider);
    if (context.mounted) showMessage(context, s.switchedTo(serverLabel(url)));
  } catch (e) {
    if (context.mounted) showMessage(context, errorText(s, e), error: true);
  }
}

Future<void> removeServer(BuildContext context, WidgetRef ref, String url) async {
  final s = context.s;
  final ok = await confirm(context,
      title: s.removeServerTitle(serverLabel(url)),
      message: s.removeServerMessage,
      action: s.remove,
      destructive: true);
  if (!ok) return;
  await ref.read(configProvider).removeOtherServer(url);
  ref.invalidate(otherServersProvider);
}

/// Menüeinträge für das Server-Menü in der Seitenleiste.
List<Widget> serverMenuEntries(BuildContext context, WidgetRef ref, String current) {
  final s = context.s;
  final others = ref.watch(otherServersProvider);
  return [
    MenuItemButton(
      leadingIcon: const Icon(Icons.check, size: 16),
      onPressed: () {},
      child: Text(serverLabel(current)),
    ),
    for (final u in others)
      SubmenuButton(
        leadingIcon: const Icon(Icons.dns_outlined, size: 16),
        menuChildren: [
          MenuItemButton(
            leadingIcon: const Icon(Icons.swap_horiz, size: 16),
            onPressed: () => switchServer(context, ref, u),
            child: Text(s.switchToServer),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.delete_outline, size: 16),
            onPressed: () => removeServer(context, ref, u),
            child: Text(s.remove),
          ),
        ],
        child: Text(serverLabel(u)),
      ),
    const Divider(),
    MenuItemButton(
      leadingIcon: const Icon(Icons.add, size: 16),
      onPressed: () => showAddServerDialog(context),
      child: Text(s.addServer),
    ),
  ];
}

Future<void> showAddServerDialog(BuildContext context) =>
    showDialog(context: context, builder: (_) => const _AddServerDialog());

class _AddServerDialog extends ConsumerStatefulWidget {
  const _AddServerDialog();
  @override
  ConsumerState<_AddServerDialog> createState() => _AddServerDialogState();
}

class _AddServerDialogState extends ConsumerState<_AddServerDialog> {
  final _server = TextEditingController();
  final _token = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  bool _useToken = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _server.dispose();
    _token.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final s = context.s;
    final url = normalizeServerUrl(_server.text);
    if (url.isEmpty) {
      setState(() => _error = s.enterServer);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = _useToken
          ? _token.text.trim()
          : await PaperlessClient.obtainToken(url, _user.text.trim(), _password.text);
      if (token.isEmpty) throw const ApiException(ApiErrorKind.unauthorized);
      await ref.read(sessionProvider.notifier).addServer(url, token);
      _resetViewState(ref);
      ref.invalidate(otherServersProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AlertDialog(
      title: Text(s.addServer),
      content: SizedBox(
        width: 440,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _server,
            autofocus: true,
            decoration: InputDecoration(labelText: s.serverAddress, hintText: 'https://paperless.example.org'),
          ),
          const SizedBox(height: 14),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(s.apiToken)),
              ButtonSegment(value: false, label: Text(s.usernamePassword)),
            ],
            selected: {_useToken},
            onSelectionChanged: (v) => setState(() => _useToken = v.first),
          ),
          const SizedBox(height: 14),
          if (_useToken)
            TextField(
              controller: _token,
              obscureText: true,
              decoration: InputDecoration(labelText: s.apiToken),
              onSubmitted: (_) => _add(),
            )
          else ...[
            TextField(controller: _user, decoration: InputDecoration(labelText: s.username)),
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(labelText: s.password),
              onSubmitted: (_) => _add(),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: _busy ? null : _add,
          child: _busy
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(s.addAndSwitch),
        ),
      ],
    );
  }
}
