import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/server.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';
import 'admin_strings.dart';

final systemStatusProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(clientProvider).systemStatus(),
);

/// Systemstatus wie in der Weboberfläche: Umgebung, Datenbank,
/// Aufgabenwarteschlange und Zustand (Index, Klassifikator, Integritätsprüfung).
class SystemStatusView extends ConsumerWidget {
  const SystemStatusView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final status = ref.watch(systemStatusProvider);
    return status.when(
      loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => Center(child: Text(errorText(s, e))),
      data: (j) {
        Map<String, dynamic> m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : {};
        final storage = m(j['storage']);
        final db = m(j['database']);
        final mig = m(db['migration_status']);
        final tasks = m(j['tasks']);
        final pending = (mig['unapplied_migrations'] as List?)?.length ?? 0;

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: ToolButton(
                icon: Icons.refresh,
                tooltip: s.reload,
                onPressed: () => ref.invalidate(systemStatusProvider),
              ),
            ),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _Card(title: s.environment, rows: [
                  _Line(s.paperlessVersion, '${j['pngx_version'] ?? '–'}'),
                  _Line(s.installType, '${j['install_type'] ?? '–'}'),
                  _Line(s.serverOs, '${j['server_os'] ?? '–'}'),
                  _Line(
                    s.mediaStorage,
                    storage.isEmpty
                        ? '–'
                        : s.storageFree(_size(storage['available']), _size(storage['total'])),
                    progress: storage.isEmpty
                        ? null
                        : 1 - (_num(storage['available']) / (_num(storage['total']) == 0 ? 1 : _num(storage['total']))),
                  ),
                ]),
                _Card(title: s.database, rows: [
                  _Line('Typ', '${db['type'] ?? '–'}'),
                  _Line(s.dbStatus, '', status: '${db['status'] ?? ''}', error: db['error']),
                  _Line(s.migrations, pending == 0 ? s.migrationsOk : s.nPendingMigrations(pending),
                      status: pending == 0 ? 'OK' : 'WARNING'),
                ]),
                _Card(title: s.tasksQueue, rows: [
                  _Line(s.redisStatus, '', status: '${tasks['redis_status'] ?? ''}', error: tasks['redis_error']),
                  _Line(s.celeryStatus, '', status: '${tasks['celery_status'] ?? ''}', error: tasks['celery_error']),
                ]),
                _Card(title: s.health, rows: [
                  _Line(s.searchIndex, _when(s, tasks['index_last_modified']),
                      status: '${tasks['index_status'] ?? ''}', error: tasks['index_error'], task: 'index_optimize'),
                  _Line(s.classifier, _when(s, tasks['classifier_last_trained']),
                      status: '${tasks['classifier_status'] ?? ''}', error: tasks['classifier_error'], task: 'train_classifier'),
                  _Line(s.sanityChecker, _when(s, tasks['sanity_check_last_run']),
                      status: '${tasks['sanity_check_status'] ?? ''}', error: tasks['sanity_check_error'], task: 'check_sanity'),
                ]),
              ],
            ),
          ],
        );
      },
    );
  }
}

double _num(Object? v) => v is num ? v.toDouble() : 0;

String _size(Object? v) {
  var b = _num(v);
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var i = 0;
  while (b >= 1024 && i < units.length - 1) {
    b /= 1024;
    i++;
  }
  return '${b.toStringAsFixed(i < 3 ? 0 : 1)} ${units[i]}';
}

String _when(S s, Object? v) {
  final d = v is String ? DateTime.tryParse(v)?.toLocal() : null;
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return s.lastRun('${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}');
}

class _Line {
  final String label;
  final String value;
  final String? status;
  final Object? error;
  final double? progress;
  final String? task;
  const _Line(this.label, this.value, {this.status, this.error, this.progress, this.task});
}

class _Card extends ConsumerWidget {
  final String title;
  final List<_Line> rows;
  const _Card({required this.title, required this.rows});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;

    Widget badge(String st) {
      final (label, color, icon) = switch (st.toUpperCase()) {
        'OK' => (s.statusOk, Colors.green.shade600, Icons.check_circle),
        'WARNING' => (s.statusWarning, Colors.orange.shade700, Icons.warning_amber_rounded),
        '' => ('–', surfaces.muted, Icons.remove_circle_outline),
        _ => (s.statusError, scheme.error, Icons.error),
      };
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w600)),
      ]);
    }

    return Container(
      width: 400,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaces.canvas,
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(r.label, style: TextStyle(fontSize: 12.5, color: surfaces.muted))),
                  if (r.status != null) badge(r.status!),
                  if (r.task != null) ...[
                    const SizedBox(width: 6),
                    ToolButton(
                      icon: Icons.play_arrow_rounded,
                      tooltip: s.runNow,
                      onPressed: () async {
                        try {
                          await ref.read(clientProvider).runTask(r.task!);
                          ref.invalidate(tasksProvider);
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.taskStarted)));
                        } catch (e) {
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(s, e))));
                        }
                      },
                    ),
                  ],
                ]),
                if (r.value.isNotEmpty)
                  Text(r.value, style: const TextStyle(fontSize: 13)),
                if (r.progress != null) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: r.progress!.clamp(0, 1),
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ],
                if (r.error is String && (r.error as String).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: SelectableText(r.error as String,
                        style: TextStyle(fontSize: 11.5, color: scheme.error)),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}
