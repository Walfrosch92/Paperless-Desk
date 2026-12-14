import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/api/paperless_client.dart';
import '../../core/state/documents.dart';
import '../../core/state/server.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';

/// Hintergrundaufgaben des Servers und Server-Protokolle.
class TasksPage extends ConsumerWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 2,
      child: ColoredBox(
        color: surfaces.list,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: kTitlebarInset),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.pending_actions_outlined,
                    size: 20,
                    color: scheme.accentText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${s.tasks} & ${s.logs}', style: t.titleMedium),
                        Text(s.tasksSub, style: t.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.only(left: 12),
                dividerColor: Colors.transparent,
                tabs: [
                  Tab(text: s.tasks),
                  Tab(text: s.logs),
                ],
              ),
            ),
            Divider(height: 1, color: surfaces.hairline),
            const Expanded(child: TabBarView(children: [_TaskList(), _Logs()])),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aufgaben
// ---------------------------------------------------------------------------

class _TaskList extends ConsumerStatefulWidget {
  const _TaskList();
  @override
  ConsumerState<_TaskList> createState() => _TaskListState();
}

class _TaskListState extends ConsumerState<_TaskList> {
  TaskState? _filter;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Laufende Aufgaben regelmäßig nachladen.
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      final tasks = ref.read(tasksProvider).value ?? const [];
      if (tasks.any(
        (t) => t.state == TaskState.pending || t.state == TaskState.started,
      )) {
        ref.invalidate(tasksProvider);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _ack(List<int>? ids) async {
    try {
      await ref.read(clientProvider).acknowledgeTasks(ids);
      ref.invalidate(tasksProvider);
    } catch (e) {
      if (mounted) showMessage(context, errorText(context.s, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final async = ref.watch(tasksProvider);
    final all = async.value ?? const <PaperlessTask>[];
    int n(TaskState? st) => st == null
        ? all.length
        : all.where((t) => _group(t.state) == st).length;
    final tasks = _filter == null
        ? all
        : all.where((t) => _group(t.state) == _filter).toList();
    final unread = all.where((t) => !t.acknowledged).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (st, l) in [
                      (null, s.allStates),
                      (TaskState.failure, s.taskFailed),
                      (TaskState.started, s.taskRunning),
                      (TaskState.pending, s.taskQueued),
                      (TaskState.success, s.taskDone),
                    ])
                      ChoiceChip(
                        label: Text('$l (${n(st)})'),
                        selected: _filter == st,
                        onSelected: (_) => setState(() => _filter = st),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
              if (unread > 0)
                TextButton.icon(
                  onPressed: () => _ack(null),
                  icon: const Icon(Icons.done_all, size: 17),
                  label: Text(s.markAllRead),
                ),
              ToolButton(
                icon: Icons.refresh,
                tooltip: s.reload,
                onPressed: () => ref.invalidate(tasksProvider),
              ),
            ],
          ),
        ),
        Expanded(
          child: async.when(
            skipLoadingOnRefresh: true,
            loading: () =>
                const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            error: (e, _) => EmptyState(
              icon: Icons.cloud_off_outlined,
              title: s.loadFailed,
              message: errorText(s, e),
              action: OutlinedButton(
                onPressed: () => ref.invalidate(tasksProvider),
                child: Text(s.retry),
              ),
            ),
            data: (_) => tasks.isEmpty
                ? EmptyState(icon: Icons.task_alt, title: s.noTasks)
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 24,
                      endIndent: 24,
                      color: surfaces.hairline,
                    ),
                    itemBuilder: (_, i) => _row(tasks[i]),
                  ),
          ),
        ),
      ],
    );
  }

  /// „started“ und „unknown“ zählen wie laufend/wartend.
  static TaskState _group(TaskState s) =>
      s == TaskState.unknown ? TaskState.pending : s;

  Widget _row(PaperlessTask task) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (icon, color, label) = switch (task.state) {
      TaskState.success => (
        Icons.check_circle_outline,
        scheme.accentText,
        s.taskDone,
      ),
      TaskState.failure => (Icons.error_outline, scheme.error, s.taskFailed),
      TaskState.started => (Icons.sync, scheme.tertiary, s.taskRunning),
      _ => (Icons.schedule, surfaces.muted, s.taskQueued),
    };
    final title = task.fileName ?? task.name ?? task.type;
    final when = task.done ?? task.created;
    return Opacity(
      opacity: task.acknowledged ? 0.6 : 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 16, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: task.state == TaskState.started
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  : Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.isEmpty ? task.taskId : title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      label,
                      if (task.name != null && task.name != title) task.name!,
                      formatDateTime(context, when),
                    ].join(' · '),
                    style: TextStyle(fontSize: 12, color: surfaces.muted),
                  ),
                  if (task.result != null && task.result!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    SelectableText(
                      task.result!,
                      minLines: 1,
                  maxLines: task.state == TaskState.failure ? 6 : 2,
                      style: TextStyle(
                        fontSize: 12,
                        color: task.state == TaskState.failure
                            ? scheme.error
                            : surfaces.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (task.documentId != null)
              TextButton(
                onPressed: () {
                  ref.read(sidebarProvider.notifier).select(const AllItem());
                  ref.read(selectionProvider.notifier).only(task.documentId!);
                },
                child: Text(s.openDocument),
              ),
            if (!task.acknowledged)
              ToolButton(
                icon: Icons.done,
                tooltip: s.markRead,
                onPressed: () => _ack([task.id]),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Protokolle
// ---------------------------------------------------------------------------

class _Logs extends ConsumerStatefulWidget {
  const _Logs();
  @override
  ConsumerState<_Logs> createState() => _LogsState();
}

class _LogsState extends ConsumerState<_Logs> {
  String? _name;
  String _query = '';
  bool _onlyProblems = false;
  bool _auto = false;
  Timer? _timer;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _setAuto(bool v) {
    setState(() => _auto = v);
    _timer?.cancel();
    if (v) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (_name != null) ref.invalidate(logProvider(_name!));
      });
    }
  }

  static final _level = RegExp(r'\[(DEBUG|INFO|WARNING|ERROR|CRITICAL)\]');

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final names = ref.watch(logNamesProvider);

    return names.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => EmptyState(
        icon: Icons.lock_outline,
        title: e is ApiException && e.kind == ApiErrorKind.forbidden
            ? s.logsForbidden
            : s.loadFailed,
        message: e is ApiException && e.kind == ApiErrorKind.forbidden
            ? null
            : errorText(s, e),
      ),
      data: (list) {
        if (list.isEmpty)
          return EmptyState(icon: Icons.notes, title: s.noTasks);
        final name = _name != null && list.contains(_name)
            ? _name!
            : list.first;
        final log = ref.watch(logProvider(name));
        final q = _query.toLowerCase();
        final lines = (log.value ?? const <String>[]).where((l) {
          if (_onlyProblems &&
              !(l.contains('[WARNING]') ||
                  l.contains('[ERROR]') ||
                  l.contains('[CRITICAL]'))) {
            return false;
          }
          return q.isEmpty || l.toLowerCase().contains(q);
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 16, 8),
              child: Row(
                children: [
                  SegmentedButton<String>(
                    segments: [
                      for (final n in list)
                        ButtonSegment(value: n, label: Text(n)),
                    ],
                    selected: {name},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _name = v.first),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 220,
                    child: TextField(
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: const Icon(Icons.search, size: 18),
                        hintText: s.filterLog,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text(s.onlyErrors),
                    selected: _onlyProblems,
                    onSelected: (v) => setState(() => _onlyProblems = v),
                  ),
                  const Spacer(),
                  Text(s.autoRefresh, style: const TextStyle(fontSize: 12)),
                  Switch(value: _auto, onChanged: _setAuto),
                  ToolButton(
                    icon: Icons.copy_all_outlined,
                    tooltip: s.copyText,
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: lines.join('\n')),
                    ),
                  ),
                  ToolButton(
                    icon: Icons.refresh,
                    tooltip: s.reload,
                    onPressed: () => ref.invalidate(logProvider(name)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                decoration: BoxDecoration(
                  color: surfaces.canvas,
                  borderRadius: BorderRadius.circular(kRadius),
                  border: Border.all(color: surfaces.hairline),
                ),
                child: log.when(
                  skipLoadingOnRefresh: true,
                  loading: () => const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  error: (e, _) => Center(child: Text(errorText(s, e))),
                  data: (_) => SelectionArea(
                    child: ListView.builder(
                      controller: _scroll,
                      reverse: true, // neueste Zeilen unten, Start am Ende
                      padding: const EdgeInsets.all(12),
                      itemCount: lines.length,
                      itemBuilder: (_, i) {
                        final l = lines[lines.length - 1 - i];
                        final lvl = _level.firstMatch(l)?.group(1);
                        final color = switch (lvl) {
                          'ERROR' || 'CRITICAL' => scheme.error,
                          'WARNING' => const Color(0xFFE5B53A),
                          'DEBUG' => surfaces.muted,
                          _ => null,
                        };
                        return Text(
                          l,
                          style: TextStyle(
                            fontFamily: 'Menlo',
                            fontFamilyFallback: const ['Consolas', 'monospace'],
                            fontSize: 12,
                            height: 1.45,
                            color: color,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
