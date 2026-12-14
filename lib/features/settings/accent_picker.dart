import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/server.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';

/// Designfarbe wählen – wie „Designfarbe“ in der Paperless-Weboberfläche.
class AccentPicker extends ConsumerStatefulWidget {
  const AccentPicker({super.key});
  @override
  ConsumerState<AccentPicker> createState() => _AccentPickerState();
}

class _AccentPickerState extends ConsumerState<AccentPicker> {
  static const _swatches = [
    Color(0xFF17541F), // Paperless-Grün (Standard)
    Color(0xFF1E6FD9),
    Color(0xFF3949AB),
    Color(0xFF7B4CC2),
    Color(0xFFB03A8C),
    Color(0xFFC62828),
    Color(0xFFD9822B),
    Color(0xFFB8930B),
    Color(0xFF00897B),
    Color(0xFF546E7A),
    Color(0xFF424242),
  ];

  late final TextEditingController _hex;

  @override
  void initState() {
    super.initState();
    final accent = ref.read(appSettingsProvider).accent;
    _hex = TextEditingController(text: accent?.startsWith('#') == true ? accent : '');
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _set(String? v) => ref.read(appSettingsProvider.notifier).setAccent(v);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final accent = ref.watch(appSettingsProvider).accent;
    final mode = accent == null ? 'default' : (accent == 'server' ? 'server' : 'custom');
    final serverColor = parseHexColor(ref.watch(clientProvider).themeColor);
    final current = parseHexColor(accent);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.themeColor, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'default', label: Text(s.themeColorDefault)),
              ButtonSegment(value: 'server', label: Text(s.themeColorServer)),
              ButtonSegment(value: 'custom', label: Text(s.themeColorCustom)),
            ],
            selected: {mode},
            onSelectionChanged: (v) => switch (v.first) {
              'default' => _set(null),
              'server' => _set('server'),
              _ => _set(colorToHexString(current ?? serverColor ?? _swatches[2])),
            },
          ),
        ),
        if (mode == 'server' && serverColor == null) ...[
          const SizedBox(height: 8),
          Text(s.themeColorServerNone, style: TextStyle(fontSize: 11.5, color: surfaces.muted)),
        ],
        if (mode == 'custom') ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in _swatches)
              Tooltip(
                message: colorToHexString(c),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    _hex.text = colorToHexString(c);
                    _set(colorToHexString(c));
                  },
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: current == c ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: current == c ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            width: 200,
            child: TextField(
              controller: _hex,
              decoration: InputDecoration(
                isDense: true,
                labelText: s.hexColor,
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(color: current ?? Colors.transparent, shape: BoxShape.circle),
                  ),
                ),
              ),
              onChanged: (v) {
                final c = parseHexColor(v.trim());
                if (c != null) _set(colorToHexString(c));
              },
            ),
          ),
        ],
      ]),
    );
  }
}


/// Schalter: eigenes Logo der Weboberfläche anzeigen.
class ServerLogoSwitch extends ConsumerWidget {
  const ServerLogoSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final hasLogo = ref.watch(clientProvider).appLogoPath != null;
    return SwitchListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      title: Text(s.showServerLogo, style: const TextStyle(fontSize: 13)),
      subtitle: Text(hasLogo ? s.showServerLogoHint : s.noServerLogo, style: const TextStyle(fontSize: 11.5)),
      value: hasLogo && ref.watch(showServerLogoProvider),
      onChanged: hasLogo ? (v) => ref.read(showServerLogoProvider.notifier).set(v) : null,
    );
  }
}
