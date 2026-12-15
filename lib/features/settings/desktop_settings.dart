import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/desktop.dart';
import '../../core/platform/tray.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';

/// Einstellungen der Desktop-Funktionen: Mitteilungen, überwachter Ordner,
/// systemweites Tastenkürzel für die Schnellsuche.
enum DesktopPart { notifications, watchFolder, hotkey }

class DesktopSettings extends ConsumerWidget {
  /// Welcher Teil – jeder hat in den Einstellungen eine eigene Seite.
  final DesktopPart part;
  const DesktopSettings(this.part, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final p = ref.watch(desktopPrefsProvider);
    final n = ref.read(desktopPrefsProvider.notifier);
    final t = Theme.of(context).textTheme;
    final surfaces = Surfaces.of(context);

    Widget pad(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: child,
        );
    Widget labelled(String label, String? sub, Widget trailing) => pad(Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 13)),
              if (sub != null)
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: t.bodySmall)),
            ]),
          ),
          const SizedBox(width: 12),
          trailing,
        ]));

    return Column(children: [
      if (part == DesktopPart.notifications) ...[
        labelled(s.notifyDone, s.notifyDoneHint, Switch(value: p.notifyDone, onChanged: n.setNotify)),
        Divider(height: 1, color: surfaces.hairline),
        labelled(s.showTray, s.showTrayHint,
            Switch(value: ref.watch(trayEnabledProvider), onChanged: ref.read(trayEnabledProvider.notifier).set)),
      ],
      if (part == DesktopPart.watchFolder) ...[
      labelled(
        s.watchFolder,
        s.watchFolderHint,
        Switch(
          value: p.watchFolder != null,
          onChanged: (v) async {
            if (!v) return n.setWatchFolder(null);
            final dir = await FilePicker.getDirectoryPath(dialogTitle: s.watchFolder);
            if (dir != null) await n.setWatchFolder(dir);
          },
        ),
      ),
      if (p.watchFolder != null)
        pad(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.folder_outlined, size: 16, color: surfaces.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(p.watchFolder!, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            TextButton(
              onPressed: () async {
                final dir = await FilePicker.getDirectoryPath(dialogTitle: s.watchFolder);
                if (dir != null) await n.setWatchFolder(dir);
              },
              child: Text(s.chooseFolder),
            ),
          ]),
          const SizedBox(height: 8),
          Text(s.afterUpload, style: t.bodySmall),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'move', label: Text(s.afterUploadMove)),
              ButtonSegment(value: 'delete', label: Text(s.afterUploadDelete)),
              ButtonSegment(value: 'keep', label: Text(s.afterUploadKeep)),
            ],
            selected: {p.watchAfter},
            onSelectionChanged: (v) => n.setWatchAfter(v.first),
          ),
        ])),
      ],
      if (part == DesktopPart.hotkey && (Platform.isMacOS || Platform.isWindows))
        labelled(
          s.quickSearch,
          s.quickSearchHint,
          DropdownButton<String>(
            value: kGlobalHotkeys.contains(p.globalHotkey) ? p.globalHotkey : '',
            underline: const SizedBox.shrink(),
            items: [
              for (final k in kGlobalHotkeys) DropdownMenuItem(value: k, child: Text(hotkeyLabel(k))),
            ],
            onChanged: (v) => n.setHotkey(v ?? ''),
          ),
        ),
    ]);
  }
}
