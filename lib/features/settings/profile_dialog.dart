import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/paperless_client.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../admin/admin_strings.dart';
import '../../shared/widgets.dart';

/// Eigenes Profil: Name, E-Mail, Kennwort, API-Token, Zwei-Faktor.
Future<void> showProfileDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _ProfileDialog());

final _profileProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(clientProvider).profile(),
);

class _ProfileDialog extends ConsumerStatefulWidget {
  const _ProfileDialog();
  @override
  ConsumerState<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends ConsumerState<_ProfileDialog> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _loaded = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _pw, _pw2]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Map<String, dynamic> p) {
    if (_loaded) return;
    _loaded = true;
    _first.text = '${p['first_name'] ?? ''}';
    _last.text = '${p['last_name'] ?? ''}';
    _email.text = '${p['email'] ?? ''}';
  }

  Future<void> _save() async {
    final s = context.s;
    if (_pw.text.isNotEmpty && _pw.text != _pw2.text) {
      setState(() => _error = s.passwordsDiffer);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(clientProvider).saveProfile({
        'first_name': _first.text.trim(),
        'last_name': _last.text.trim(),
        'email': _email.text.trim(),
        if (_pw.text.isNotEmpty) 'password': _pw.text,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.profileSaved)));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _regenerate() async {
    final s = context.s;
    final ok = await confirm(context,
        title: s.regenerateToken, message: s.regenerateTokenMsg, action: s.regenerateToken, destructive: true);
    if (!ok || !mounted) return;
    final client = ref.read(clientProvider);
    try {
      final token = await client.regenerateToken();
      // Neuen Token speichern und die Sitzung damit neu aufbauen.
      await ref.read(sessionProvider.notifier).login(client.baseUrl, token);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.tokenRegenerated)));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(s, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final profile = ref.watch(_profileProvider);
    final client = ref.watch(clientProvider);

    return AlertDialog(
      title: Text(s.profile),
      content: SizedBox(
        width: 500,
        child: profile.when(
          loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          error: (e, _) => Text(
            e is ApiException && e.kind == ApiErrorKind.notFound ? s.profileUnavailable : errorText(s, e),
          ),
          data: (p) {
            _fill(p);
            final mfa = p['is_mfa_enabled'] == true;
            return SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 8),
                Text(client.info.username ?? '', style: TextStyle(color: surfaces.muted, fontSize: 12.5)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: _first, decoration: InputDecoration(labelText: s.firstName))),
                  const SizedBox(width: 12),
                  Expanded(child: TextField(controller: _last, decoration: InputDecoration(labelText: s.lastName))),
                ]),
                const SizedBox(height: 12),
                TextField(controller: _email, decoration: InputDecoration(labelText: s.email)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _pw,
                      obscureText: true,
                      decoration: InputDecoration(labelText: s.newPassword, helperText: s.passwordKeep),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _pw2,
                      obscureText: true,
                      decoration: InputDecoration(labelText: s.confirmPassword, helperText: ''),
                    ),
                  ),
                ]),
                const SizedBox(height: 18),
                Text(s.apiToken, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: Text(
                      '${client.token.substring(0, client.token.length.clamp(0, 6))}••••••••••••',
                      style: const TextStyle(fontFamily: 'Menlo', fontSize: 12.5),
                    ),
                  ),
                  ToolButton(
                    icon: Icons.copy,
                    tooltip: s.copyToken,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: client.token));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.tokenCopied)));
                    },
                  ),
                  const SizedBox(width: 4),
                  OutlinedButton(onPressed: _regenerate, child: Text(s.regenerateToken)),
                ]),
                const SizedBox(height: 18),
                Text(s.twoFactor, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(children: [
                  Icon(mfa ? Icons.verified_user : Icons.shield_outlined,
                      size: 18, color: mfa ? Colors.green.shade600 : surfaces.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(mfa ? s.twoFactorOn : s.twoFactorOff)),
                  if (mfa)
                    OutlinedButton(
                      onPressed: () async {
                        final ok = await confirm(context,
                            title: s.twoFactorDisable,
                            message: s.twoFactorDisableMsg,
                            action: s.twoFactorDisable,
                            destructive: true);
                        if (!ok) return;
                        try {
                          await client.totpDisable();
                          ref.invalidate(_profileProvider);
                        } catch (e) {
                          if (mounted) setState(() => _error = errorText(s, e));
                        }
                      },
                      child: Text(s.twoFactorDisable),
                    )
                  else
                    OutlinedButton(
                      onPressed: () async {
                        await showDialog<void>(context: context, builder: (_) => const _TotpDialog());
                        ref.invalidate(_profileProvider);
                      },
                      child: Text(s.twoFactorSetup),
                    ),
                ]),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12.5)),
                ],
              ]),
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: _busy || !profile.hasValue ? null : _save,
          child: Text(s.save),
        ),
      ],
    );
  }
}

/// Zwei-Faktor einrichten: QR-Code, Code eingeben, Wiederherstellungscodes zeigen.
class _TotpDialog extends ConsumerStatefulWidget {
  const _TotpDialog();
  @override
  ConsumerState<_TotpDialog> createState() => _TotpDialogState();
}

class _TotpDialogState extends ConsumerState<_TotpDialog> {
  final _code = TextEditingController();
  Map<String, dynamic>? _setup;
  List<String>? _recovery;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(clientProvider).totpSetup().then((v) {
      if (mounted) setState(() => _setup = v);
    }, onError: (Object e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final codes = await ref.read(clientProvider).totpActivate('${_setup!['secret']}', _code.text.trim());
      if (mounted) setState(() => _recovery = codes);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final setup = _setup;
    return AlertDialog(
      title: Text(s.twoFactor),
      content: SizedBox(
        width: 420,
        child: _recovery != null
            ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.recoveryCodesHint, style: TextStyle(fontSize: 12.5, color: surfaces.muted)),
                const SizedBox(height: 12),
                SelectableText(_recovery!.join('\n'), style: const TextStyle(fontFamily: 'Menlo', fontSize: 13)),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Clipboard.setData(ClipboardData(text: _recovery!.join('\n'))),
                    icon: const Icon(Icons.copy, size: 16),
                    label: Text(s.copyText),
                  ),
                ),
              ])
            : setup == null
                ? SizedBox(
                    height: 140,
                    child: Center(
                      child: _error != null ? Text(_error!) : const CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(s.twoFactorScan, style: TextStyle(fontSize: 12.5, color: surfaces.muted)),
                    const SizedBox(height: 12),
                    if (setup['qr_svg'] is String)
                      Center(
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(8),
                          child: SvgPicture.string(setup['qr_svg'] as String, width: 180, height: 180),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Text(s.secret, style: TextStyle(fontSize: 11.5, color: surfaces.muted)),
                    SelectableText('${setup['secret']}', style: const TextStyle(fontFamily: 'Menlo', fontSize: 12.5)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      autofocus: true,
                      decoration: InputDecoration(labelText: s.code),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _verify(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12.5)),
                    ],
                  ]),
      ),
      actions: [
        if (_recovery == null) ...[
          TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
          FilledButton(
            onPressed: _busy || setup == null || _code.text.trim().length < 6 ? null : _verify,
            child: Text(s.verify),
          ),
        ] else
          FilledButton(onPressed: () => Navigator.pop(context), child: Text(s.close)),
      ],
    );
  }
}
