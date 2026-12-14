import 'package:material_ui/material_ui.dart';

import '../../design/theme.dart';
import '../../l10n/strings.dart';
import 'admin_strings.dart';

/// Objektarten der globalen Rechte – Reihenfolge wie in der Weboberfläche.
const kPermissionModels = [
  'document',
  'tag',
  'correspondent',
  'documenttype',
  'storagepath',
  'savedview',
  'paperlesstask',
  'applicationconfiguration',
  'uisettings',
  'logentry',
  'note',
  'mailaccount',
  'mailrule',
  'user',
  'group',
  'sharelink',
  'customfield',
  'workflow',
  'processedmail',
];

const kPermissionActions = ['view', 'add', 'change', 'delete'];

/// Matrix der globalen Rechte (Codenamen wie „view_document“).
/// [inherited] sind Rechte aus Gruppen: angezeigt, aber nicht änderbar.
class PermissionMatrix extends StatelessWidget {
  final Set<String> perms;
  final Set<String> inherited;
  final ValueChanged<Set<String>> onChanged;
  const PermissionMatrix({
    super.key,
    required this.perms,
    required this.onChanged,
    this.inherited = const {},
  });

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final head = TextStyle(fontSize: 11.5, color: surfaces.muted, fontWeight: FontWeight.w600);

    String code(String a, String m) => '${a}_$m';
    bool has(String c) => perms.contains(c) || inherited.contains(c);

    Widget cell(String a, String m) {
      final c = code(a, m);
      final inh = inherited.contains(c);
      return Center(
        child: Checkbox(
          visualDensity: VisualDensity.compact,
          value: has(c),
          onChanged: inh
              ? null
              : (v) => onChanged({...perms}..toggle(c, v == true)),
        ),
      );
    }

    Widget allCell(String m) {
      final codes = [for (final a in kPermissionActions) code(a, m)];
      final n = codes.where(has).length;
      return Center(
        child: Checkbox(
          visualDensity: VisualDensity.compact,
          tristate: true,
          value: n == 0 ? false : (n == codes.length ? true : null),
          onChanged: (_) {
            final next = {...perms};
            if (n == codes.length) {
              next.removeAll(codes);
            } else {
              next.addAll(codes.where((c) => !inherited.contains(c)));
            }
            onChanged(next);
          },
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.permissionsGlobal, style: const TextStyle(fontSize: 12.5)),
        const SizedBox(height: 2),
        Text(s.permissionsGlobalHint, style: TextStyle(fontSize: 11.5, color: surfaces.muted)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: surfaces.hairline),
            borderRadius: BorderRadius.circular(kRadius),
          ),
          child: Table(
            columnWidths: const {0: FlexColumnWidth(2.4)},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(color: surfaces.canvas),
                children: [
                  Padding(padding: const EdgeInsets.all(8), child: Text('', style: head)),
                  for (final l in [s.permAll, s.permView, s.permAdd, s.permChange, s.permDelete])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(l, style: head, textAlign: TextAlign.center),
                    ),
                ],
              ),
              for (final m in kPermissionModels)
                TableRow(
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: surfaces.hairline))),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(s.permType(m), style: const TextStyle(fontSize: 12.5)),
                    ),
                    allCell(m),
                    for (final a in kPermissionActions) cell(a, m),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

extension on Set<String> {
  void toggle(String v, bool on) => on ? add(v) : remove(v);
}
