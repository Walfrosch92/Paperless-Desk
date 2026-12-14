import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/strings_more.dart';
import '../../shared/widgets.dart';

/// Protokoll der verarbeiteten E-Mails einer Regel (wie in der Weboberfläche).
Future<void> showProcessedMail(BuildContext context, int ruleId, String ruleName) => showDialog<void>(
      context: context,
      builder: (_) => _ProcessedMailDialog(ruleId: ruleId, ruleName: ruleName),
    );

class _ProcessedMailDialog extends ConsumerStatefulWidget {
  final int ruleId;
  final String ruleName;
  const _ProcessedMailDialog({required this.ruleId, required this.ruleName});

  @override
  ConsumerState<_ProcessedMailDialog> createState() => _ProcessedMailDialogState();
}

class _ProcessedMailDialogState extends ConsumerState<_ProcessedMailDialog> {
  List<Map<String, dynamic>>? _items;
  final _selected = <int>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await ref.read(clientProvider).processedMail(widget.ruleId);
      r.sort((a, b) => '${b['processed'] ?? ''}'.compareTo('${a['processed'] ?? ''}'));
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    }
  }

  Future<void> _deleteSelected() async {
    try {
      await ref.read(clientProvider).deleteProcessedMail(_selected.toList());
      _selected.clear();
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.s, e));
    }
  }

  String _when(Object? v) {
    final d = v is String ? DateTime.tryParse(v)?.toLocal() : null;
    return d == null ? '' : formatDateTime(context, d);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final items = _items;
    return AlertDialog(
      title: Text('${s.processedMail} · ${widget.ruleName}'),
      content: SizedBox(
        width: 720,
        height: 440,
        child: _error != null
            ? Center(child: Text(_error!))
            : items == null
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : items.isEmpty
                    ? EmptyState(icon: Icons.mark_email_read_outlined, title: s.processedMailEmpty)
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(s.processedMailHint, style: TextStyle(fontSize: 11.5, color: surfaces.muted)),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, _) => Divider(height: 1, color: surfaces.hairline),
                            itemBuilder: (_, i) {
                              final m = items[i];
                              final id = m['id'] as int;
                              final ok = '${m['status']}'.toUpperCase() == 'SUCCESS';
                              return CheckboxListTile(
                                dense: true,
                                value: _selected.contains(id),
                                controlAffinity: ListTileControlAffinity.leading,
                                onChanged: (v) => setState(() => v == true ? _selected.add(id) : _selected.remove(id)),
                                title: Text('${m['subject'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                  [
                                    '${s.received}: ${_when(m['received'])}',
                                    '${s.processedAt}: ${_when(m['processed'])}',
                                    '${m['folder'] ?? ''}',
                                    if (m['error'] is String && (m['error'] as String).isNotEmpty) '${m['error']}',
                                  ].where((e) => e.isNotEmpty).join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                secondary: Icon(
                                  ok ? Icons.check_circle : Icons.error,
                                  size: 18,
                                  color: ok ? Colors.green.shade600 : scheme.error,
                                ),
                              );
                            },
                          ),
                        ),
                      ]),
      ),
      actions: [
        if (_selected.isNotEmpty)
          TextButton(onPressed: _deleteSelected, child: Text(s.deleteSelected)),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(s.close)),
      ],
    );
  }
}
