import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/server.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/server_logo.dart';
import '../../shared/widgets.dart';

final appConfigProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(clientProvider).appConfig(),
);

/// Administration → Konfiguration: wie „Konfiguration“ in der Weboberfläche.
/// Leere Werte (null) bedeuten: Wert aus der Server-Konfiguration.
class AppConfigView extends ConsumerStatefulWidget {
  const AppConfigView({super.key});
  @override
  ConsumerState<AppConfigView> createState() => _AppConfigViewState();
}

class _AppConfigViewState extends ConsumerState<AppConfigView> {
  Map<String, dynamic>? _cfg;
  final _text = <String, TextEditingController>{};
  bool _busy = false;
  String? _error;

  static const _textKeys = [
    'app_title',
    'language',
    'pages',
    'image_dpi',
    'rotate_pages_threshold',
    'max_image_pixels',
    'barcode_string',
    'user_args',
  ];
  static const _numKeys = {'pages', 'image_dpi'};
  static const _floatKeys = {'rotate_pages_threshold', 'max_image_pixels'};

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Map<String, dynamic> c) {
    if (_cfg != null) return;
    _cfg = Map<String, dynamic>.from(c);
    for (final k in _textKeys) {
      final v = c[k];
      _text[k] = TextEditingController(
        text: v == null ? '' : (k == 'user_args' && v is! String ? const JsonEncoder.withIndent('  ').convert(v) : '$v'),
      );
    }
  }

  Future<void> _save() async {
    final s = context.s;
    final cfg = _cfg!;
    final data = <String, dynamic>{};
    for (final k in _textKeys) {
      final t = _text[k]!.text.trim();
      if (k == 'user_args') {
        if (t.isEmpty) {
          data[k] = null;
        } else {
          try {
            data[k] = jsonDecode(t);
          } catch (_) {
            setState(() => _error = '${s.cfgUserArgs}: ${s.invalidJson}');
            return;
          }
        }
      } else if (_numKeys.contains(k)) {
        data[k] = t.isEmpty ? null : int.tryParse(t);
      } else if (_floatKeys.contains(k)) {
        data[k] = t.isEmpty ? null : double.tryParse(t.replaceAll(',', '.'));
      } else {
        data[k] = t.isEmpty ? null : t;
      }
    }
    for (final k in [
      'output_type',
      'mode',
      'skip_archive_file',
      'unpaper_clean',
      'color_conversion_strategy',
      'deskew',
      'rotate_pages',
      'barcodes_enabled',
      'barcode_enable_asn',
      'barcode_enable_tag',
    ]) {
      data[k] = cfg[k];
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final client = ref.read(clientProvider);
      await client.saveAppConfig(cfg['id'] as int, data);
      await client.refreshUiSettings();
      ref.invalidate(serverLogoProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.configSaved)));
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickLogo() async {
    final s = context.s;
    final r = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'gif', 'svg'],
    );
    final path = r.isEmpty ? null : r.first.path;
    if (path == null) return;
    try {
      final client = ref.read(clientProvider);
      await client.uploadAppLogo(_cfg!['id'] as int, path);
      await client.refreshUiSettings();
      ref.invalidate(serverLogoProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.logoUploaded)));
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = errorText(s, e));
    }
  }

  Future<void> _removeLogo() async {
    try {
      final client = ref.read(clientProvider);
      await client.saveAppConfig(_cfg!['id'] as int, {'app_logo': null});
      await client.refreshUiSettings();
      ref.invalidate(serverLogoProvider);
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final config = ref.watch(appConfigProvider);

    return config.when(
      loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => Center(child: Text(errorText(s, e))),
      data: (c) {
        if (c.isEmpty) return Center(child: Text(s.nothingYet));
        _load(c);
        final cfg = _cfg!;

        Widget card(String title, List<Widget> children) => Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surfaces.canvas,
                borderRadius: BorderRadius.circular(kRadius),
                border: Border.all(color: surfaces.hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 10),
                ...children,
              ]),
            );

        Widget text(String key, String label, {bool multiline = false, String? hint}) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: _text[key],
                minLines: multiline ? 3 : 1,
                maxLines: multiline ? 8 : 1,
                style: multiline ? const TextStyle(fontFamily: 'Menlo', fontSize: 12.5) : null,
                decoration: InputDecoration(labelText: label, hintText: hint ?? s.cfgDefault, isDense: true),
              ),
            );

        Widget choice(String key, String label, List<(String, String)> options) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String?>(
                initialValue: cfg[key] as String?,
                isDense: true,
                decoration: InputDecoration(labelText: label, isDense: true),
                items: [
                  DropdownMenuItem<String?>(value: null, child: Text(s.cfgDefault)),
                  for (final (v, l) in options) DropdownMenuItem<String?>(value: v, child: Text(l)),
                ],
                onChanged: (v) => setState(() => cfg[key] = v),
              ),
            );

        // Ja / Nein / Server-Standard
        Widget tri(String key, String label) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: [
                    ButtonSegment(value: 0, label: Text(s.cfgDefault)),
                    ButtonSegment(value: 1, label: Text(s.yes)),
                    ButtonSegment(value: 2, label: Text(s.no)),
                  ],
                  selected: {cfg[key] == null ? 0 : (cfg[key] == true ? 1 : 2)},
                  onSelectionChanged: (v) => setState(() => cfg[key] = switch (v.first) {
                        1 => true,
                        2 => false,
                        _ => null,
                      }),
                ),
              ]),
            );

        final hasLogo = ref.watch(clientProvider).appLogoPath != null;

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            Text(s.configHint, style: TextStyle(fontSize: 12, color: surfaces.muted)),
            const SizedBox(height: 14),
            card(s.cfgGeneral, [
              text('app_title', s.appTitle, hint: 'Paperless-ngx'),
              Text(s.appLogo, style: const TextStyle(fontSize: 12.5)),
              const SizedBox(height: 6),
              Row(children: [
                if (hasLogo) const ServerLogo(height: 40, maxWidth: 200) else Text('–', style: TextStyle(color: surfaces.muted)),
                const Spacer(),
                if (hasLogo) TextButton(onPressed: _removeLogo, child: Text(s.removeLogo)),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: _pickLogo,
                  icon: const Icon(Icons.image_outlined, size: 17),
                  label: Text(s.chooseLogo),
                ),
              ]),
            ]),
            card(s.cfgOcr, [
              Row(children: [
                Expanded(
                  child: choice('output_type', s.cfgOutputType, const [
                    ('pdf', 'PDF'),
                    ('pdfa', 'PDF/A'),
                    ('pdfa-1', 'PDF/A-1'),
                    ('pdfa-2', 'PDF/A-2'),
                    ('pdfa-3', 'PDF/A-3'),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: choice('mode', s.cfgMode, const [
                    ('skip', 'skip'),
                    ('redo', 'redo'),
                    ('force', 'force'),
                    ('skip_noarchive', 'skip_noarchive'),
                  ]),
                ),
              ]),
              Row(children: [
                Expanded(child: text('language', s.cfgLanguage)),
                const SizedBox(width: 12),
                Expanded(child: text('pages', s.cfgPages)),
              ]),
              Row(children: [
                Expanded(
                  child: choice('skip_archive_file', s.cfgSkipArchive, const [
                    ('never', 'never'),
                    ('with_text', 'with_text'),
                    ('always', 'always'),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: choice('unpaper_clean', s.cfgClean, const [
                    ('clean', 'clean'),
                    ('clean-final', 'clean-final'),
                    ('none', 'none'),
                  ]),
                ),
              ]),
              Row(children: [
                Expanded(child: text('image_dpi', s.cfgImageDpi)),
                const SizedBox(width: 12),
                Expanded(child: text('rotate_pages_threshold', s.cfgRotateThreshold)),
                const SizedBox(width: 12),
                Expanded(child: text('max_image_pixels', s.cfgMaxPixels)),
              ]),
              choice('color_conversion_strategy', s.cfgColor, const [
                ('LeaveColorUnchanged', 'LeaveColorUnchanged'),
                ('RGB', 'RGB'),
                ('UseDeviceIndependentColor', 'UseDeviceIndependentColor'),
                ('Gray', 'Gray'),
                ('CMYK', 'CMYK'),
              ]),
              tri('deskew', s.cfgDeskew),
              tri('rotate_pages', s.cfgRotate),
              const SizedBox(height: 6),
              text('user_args', s.cfgUserArgs, multiline: true, hint: '{"invalidate_digital_signatures": true}'),
            ]),
            card(s.cfgBarcodes, [
              tri('barcodes_enabled', s.cfgBarcodesEnabled),
              tri('barcode_enable_asn', s.cfgBarcodeAsn),
              tri('barcode_enable_tag', s.cfgBarcodeTag),
              const SizedBox(height: 6),
              text('barcode_string', s.cfgBarcodeString, hint: 'PATCHT'),
            ]),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(onPressed: _busy ? null : _save, child: Text(s.save)),
            ),
          ],
        );
      },
    );
  }
}
