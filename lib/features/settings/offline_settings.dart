import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/offline.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../offline/offline_screen.dart';

final _offlineBytesTotalProvider = FutureProvider<int>((ref) async {
  ref.watch(offlineDocsProvider);
  final cache = await ref.watch(offlineCacheProvider.future);
  return cache == null ? 0 : cache.totalBytes();
});

String _mb(int b) => '${(b / (1024 * 1024)).toStringAsFixed(b < 10 * 1024 * 1024 ? 1 : 0)} MB';

class OfflineSettings extends ConsumerWidget {
  const OfflineSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final enabled = ref.watch(offlineEnabledProvider);
    final docs = ref.watch(offlineDocsProvider).value ?? const [];
    final bytes = ref.watch(_offlineBytesTotalProvider).value ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SwitchListTile(
        value: enabled,
        title: Text(s.offlineEnabled),
        subtitle: Text(s.offlineEnabledHint, style: TextStyle(fontSize: 12, color: surfaces.muted)),
        onChanged: (v) => ref.read(offlineEnabledProvider.notifier).set(v),
      ),
      Divider(height: 1, color: surfaces.hairline),
      Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(
            child: Text(
              '${s.offlineStored(docs.length, docs.where((d) => d.pinned).length)} · ${_mb(bytes)}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: docs.isEmpty ? null : () => showOfflineScreen(context),
            child: Text(s.offlineShow),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: docs.isEmpty ? null : () => ref.read(offlineSaverProvider).clear(),
            child: Text(s.offlineClear),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Text(s.offlineLimits, style: TextStyle(fontSize: 11.5, color: surfaces.muted)),
      ),
    ]);
  }
}
