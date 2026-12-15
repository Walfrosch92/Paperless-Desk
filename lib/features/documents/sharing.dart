import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/state/documents.dart';
import '../../core/state/server.dart';
import '../../core/state/session.dart';
import '../../design/theme.dart';
import '../../l10n/strings.dart';
import '../../shared/widgets.dart';

// ---------------------------------------------------------------------------
// Freigabelinks
// ---------------------------------------------------------------------------

Future<void> showShareLinks(BuildContext context, Document doc) =>
    showDialog(context: context, builder: (_) => _ShareLinksDialog(doc));

class _ShareLinksDialog extends ConsumerStatefulWidget {
  final Document doc;
  const _ShareLinksDialog(this.doc);
  @override
  ConsumerState<_ShareLinksDialog> createState() => _ShareLinksDialogState();
}

class _ShareLinksDialogState extends ConsumerState<_ShareLinksDialog> {
  int? _days = 7;
  String _version = 'archive';
  bool _busy = false;

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) showMessage(context, context.s.linkCopied);
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    final client = ref.read(clientProvider);
    try {
      final link = await client.createShareLink(
        widget.doc.id,
        expiration: _days == null
            ? null
            : DateTime.now().add(Duration(days: _days!)),
        fileVersion: _version,
      );
      ref.invalidate(shareLinksProvider(widget.doc.id));
      await _copy(client.shareUrl(link.slug));
    } catch (e) {
      if (mounted) showMessage(context, errorText(context.s, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(ShareLink l) async {
    try {
      await ref.read(clientProvider).deleteShareLink(l.id);
      ref.invalidate(shareLinksProvider(widget.doc.id));
    } catch (e) {
      if (mounted) showMessage(context, errorText(context.s, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final scheme = Theme.of(context).colorScheme;
    final client = ref.watch(clientProvider);
    final links = ref.watch(shareLinksProvider(widget.doc.id));

    return AlertDialog(
      title: Text(s.shareLinksTitle),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.shareLinksSub,
              style: TextStyle(fontSize: 12.5, color: surfaces.muted),
            ),
            const SizedBox(height: 14),
            links.when(
              loading: () => const SizedBox(
                height: 60,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              error: (e, _) =>
                  Text(errorText(s, e), style: TextStyle(color: scheme.error)),
              data: (list) => list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        s.noShareLinks,
                        style: TextStyle(color: surfaces.muted),
                      ),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 260),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final l in list)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Material(
                                color: surfaces.canvas,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: BorderSide(color: surfaces.hairline),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    8,
                                    4,
                                    8,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.link,
                                        size: 18,
                                        color: l.expired
                                            ? surfaces.muted
                                            : scheme.accentText,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              client.shareUrl(l.slug),
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontFamily: 'Menlo',
                                                fontFamilyFallback: const [
                                                  'Consolas',
                                                  'monospace',
                                                ],
                                                decoration: l.expired
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                            ),
                                            Text(
                                              [
                                                l.fileVersion == 'original'
                                                    ? s.fileOriginal
                                                    : s.fileArchived,
                                                if (l.expiration == null)
                                                  s.never
                                                else if (l.expired)
                                                  s.expired
                                                else
                                                  s.expiresOn(
                                                    formatDate(
                                                      context,
                                                      l.expiration,
                                                    ),
                                                  ),
                                              ].join(' · '),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: surfaces.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      ToolButton(
                                        icon: Icons.copy,
                                        tooltip: s.copyLink,
                                        onPressed: () =>
                                            _copy(client.shareUrl(l.slug)),
                                      ),
                                      ToolButton(
                                        icon: Icons.delete_outline,
                                        tooltip: s.deleteLink,
                                        onPressed: () => _delete(l),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: surfaces.hairline),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(s.expiresIn),
                const SizedBox(width: 10),
                DropdownButton<int?>(
                  value: _days,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final d in const [1, 7, 30, 365])
                      DropdownMenuItem(value: d, child: Text(s.days(d))),
                    DropdownMenuItem(value: null, child: Text(s.never)),
                  ],
                  onChanged: (v) => setState(() => _days = v),
                ),
                const SizedBox(width: 16),
                if (widget.doc.isPdfPreview)
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'archive',
                        label: Text(s.fileArchived),
                      ),
                      ButtonSegment(
                        value: 'original',
                        label: Text(s.fileOriginal),
                      ),
                    ],
                    selected: {_version},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) =>
                        setState(() => _version = v.first),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _busy ? null : _create,
                  icon: const Icon(Icons.add_link, size: 18),
                  label: Text(s.createLink),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.close),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// E-Mail
// ---------------------------------------------------------------------------

Future<void> showEmailDialog(BuildContext context, List<Document> docs) =>
    showDialog(context: context, builder: (_) => _EmailDialog(docs));

class _EmailDialog extends ConsumerStatefulWidget {
  final List<Document> docs;
  const _EmailDialog(this.docs);
  @override
  ConsumerState<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends ConsumerState<_EmailDialog> {
  final _to = TextEditingController();
  late final _subject = TextEditingController(
    text: widget.docs.length == 1
        ? widget.docs.first.title
        : '${widget.docs.length} Dokumente',
  );
  final _message = TextEditingController();
  bool _archive = true;
  bool _busy = false;
  String? _error;

  static final _mail = RegExp(r'^[^@\s,]+@[^@\s,]+\.[^@\s,]+$');

  bool get _valid {
    final parts = _to.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return parts.isNotEmpty &&
        parts.every(_mail.hasMatch) &&
        _subject.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(clientProvider)
          .emailDocuments(
            widget.docs.map((d) => d.id).toList(),
            addresses: _to.text
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .join(','),
            subject: _subject.text.trim(),
            // Paperless verlangt eine nicht leere Nachricht.
            message: _message.text.trim().isEmpty
                ? _subject.text.trim()
                : _message.text,
            useArchive: _archive,
          );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(context.s.emailSent)));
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
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(s.emailTitle),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in widget.docs.take(6))
                  Chip(
                    avatar: const Icon(Icons.attach_file, size: 15),
                    label: Text(
                      d.title.isEmpty ? '#${d.id}' : d.title,
                      overflow: TextOverflow.ellipsis,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                if (widget.docs.length > 6)
                  Chip(label: Text('+${widget.docs.length - 6}')),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _to,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: s.emailTo,
                helperText: s.emailToHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _subject,
              decoration: InputDecoration(labelText: s.emailSubject),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _message,
              minLines: 4,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: s.emailMessage,
                alignLabelWithHint: true,
              ),
            ),
            CheckboxListTile(
              value: _archive,
              onChanged: (v) => setState(() => _archive = v ?? true),
              title: Text(
                s.emailUseArchive,
                style: const TextStyle(fontSize: 13),
              ),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            Text(
              s.emailServerHint,
              style: TextStyle(fontSize: 11.5, color: surfaces.muted),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: scheme.error, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton.icon(
          onPressed: _busy || !_valid ? null : _send,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send, size: 17),
          label: Text(s.sendNow),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Berechtigungen
// ---------------------------------------------------------------------------

/// Berechtigungen für Dokumente – oder mit [onSave]/[subtitle] für beliebige
/// Objekte (z. B. mehrere Tags in der Verwaltung).
Future<void> showPermissionsDialog(BuildContext context, List<int> ids,
        {Future<void> Function(DocPermissions)? onSave, String? subtitle}) =>
    showDialog(
        context: context,
        builder: (_) => _PermissionsDialog(ids, onSave: onSave, subtitle: subtitle));

class _PermissionsDialog extends ConsumerStatefulWidget {
  final List<int> ids;
  final Future<void> Function(DocPermissions)? onSave;
  final String? subtitle;
  const _PermissionsDialog(this.ids, {this.onSave, this.subtitle});
  @override
  ConsumerState<_PermissionsDialog> createState() => _PermissionsDialogState();
}

class _PermissionsDialogState extends ConsumerState<_PermissionsDialog> {
  DocPermissions? _p;
  bool _busy = false;
  String? _error;

  /// Einzelnes Dokument: aktuelle Berechtigungen laden; sonst neu setzen.
  bool get _single => widget.ids.length == 1 && widget.onSave == null;

  @override
  void initState() {
    super.initState();
    if (!_single) {
      _p = DocPermissions(owner: ref.read(clientProvider).info.userId);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.onSave != null) {
        await widget.onSave!(_p!);
      } else {
        await ref.read(clientProvider).setPermissions(widget.ids, _p!);
        for (final id in widget.ids) {
          ref.invalidate(permissionsProvider(id));
          ref.invalidate(documentProvider(id));
        }
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(content: Text(context.s.permissionsSaved)),
      );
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
    final scheme = Theme.of(context).colorScheme;
    final users = ref.watch(usersProvider);
    final groups = ref.watch(groupsProvider);

    if (_single && _p == null) {
      final perm = ref.watch(permissionsProvider(widget.ids.first));
      if (perm.hasValue) {
        _p = perm.value;
      } else {
        return AlertDialog(
          title: Text(s.permissionsTitle),
          content: SizedBox(
            width: 520,
            height: 120,
            child: perm.hasError
                ? Text(
                    errorText(s, perm.error!),
                    style: TextStyle(color: scheme.error),
                  )
                : const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(s.close),
            ),
          ],
        );
      }
    }
    final p = _p!;
    final userList = users.value ?? const <User>[];
    final groupList = groups.value ?? const <Group>[];
    final loading = users.isLoading || groups.isLoading;
    final me = ref.read(clientProvider).info;
    final editable = p.userCanChange;

    String userName(int id) =>
        userList.where((u) => u.id == id).firstOrNull?.label ??
        (id == me.userId ? (me.username ?? '#$id') : '#$id');
    String groupName(int id) =>
        groupList.where((g) => g.id == id).firstOrNull?.name ?? '#$id';

    DocPermissions copy({
      int? Function()? owner,
      List<int>? viewUsers,
      List<int>? viewGroups,
      List<int>? changeUsers,
      List<int>? changeGroups,
    }) => DocPermissions(
      owner: owner == null ? p.owner : owner(),
      viewUsers: viewUsers ?? p.viewUsers,
      viewGroups: viewGroups ?? p.viewGroups,
      changeUsers: changeUsers ?? p.changeUsers,
      changeGroups: changeGroups ?? p.changeGroups,
      userCanChange: p.userCanChange,
    );

    final ownerIds = {...userList.map((u) => u.id), ?me.userId, ?p.owner};

    Widget section(
      String title,
      List<int> uSel,
      List<int> gSel,
      void Function(List<int>) setU,
      void Function(List<int>) setG,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        _IdPicker(
          icon: Icons.person_outline,
          label: s.users,
          selected: uSel,
          options: {for (final u in userList) u.id: u.label},
          name: userName,
          enabled: editable,
          onChanged: setU,
        ),
        const SizedBox(height: 6),
        _IdPicker(
          icon: Icons.group_outlined,
          label: s.groups,
          selected: gSel,
          options: {for (final g in groupList) g.id: g.name},
          name: groupName,
          enabled: editable,
          onChanged: setG,
        ),
      ],
    );

    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.permissionsTitle),
          Text(
            widget.subtitle ?? s.permissionsFor(widget.ids.length),
            style: TextStyle(
              fontSize: 13,
              color: surfaces.muted,
              fontWeight: FontWeight.normal,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (loading) const LinearProgressIndicator(minHeight: 2),
            if (!editable)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  s.readOnlyDoc,
                  style: TextStyle(color: scheme.error, fontSize: 12.5),
                ),
              ),
            if (!loading && userList.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  s.noUserAccess,
                  style: TextStyle(color: surfaces.muted, fontSize: 12.5),
                ),
              ),
            DropdownButtonFormField<int?>(
              initialValue: p.owner,
              decoration: InputDecoration(
                labelText: s.owner,
                prefixIcon: const Icon(Icons.badge_outlined, size: 18),
              ),
              items: [
                DropdownMenuItem(value: null, child: Text(s.noOwner)),
                for (final id in ownerIds)
                  DropdownMenuItem(value: id, child: Text(userName(id))),
              ],
              onChanged: editable
                  ? (v) => setState(() => _p = copy(owner: () => v))
                  : null,
            ),
            const SizedBox(height: 18),
            section(
              s.canView,
              p.viewUsers,
              p.viewGroups,
              (v) => setState(() => _p = copy(viewUsers: v)),
              (v) => setState(() => _p = copy(viewGroups: v)),
            ),
            const SizedBox(height: 16),
            section(
              s.canEdit,
              p.changeUsers,
              p.changeGroups,
              (v) => setState(() => _p = copy(changeUsers: v)),
              (v) => setState(() => _p = copy(changeGroups: v)),
            ),
            if (!_single) ...[
              const SizedBox(height: 14),
              Text(
                s.permissionsReplaceHint,
                style: TextStyle(fontSize: 11.5, color: surfaces.muted),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: scheme.error, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: _busy || !editable ? null : _save,
          child: Text(s.save),
        ),
      ],
    );
  }
}

/// Ausgewählte Benutzer/Gruppen als Chips plus „Hinzufügen“-Menü.
class _IdPicker extends StatelessWidget {
  final IconData icon;
  final String label;
  final List<int> selected;
  final Map<int, String> options;
  final String Function(int) name;
  final bool enabled;
  final void Function(List<int>) onChanged;

  const _IdPicker({
    required this.icon,
    required this.label,
    required this.selected,
    required this.options,
    required this.name,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final surfaces = Surfaces.of(context);
    final free = options.entries
        .where((e) => !selected.contains(e.key))
        .toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Row(
              children: [
                Icon(icon, size: 16, color: surfaces.muted),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 12.5, color: surfaces.muted),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final id in selected)
                InputChip(
                  label: Text(name(id)),
                  visualDensity: VisualDensity.compact,
                  onDeleted: enabled
                      ? () => onChanged([...selected]..remove(id))
                      : null,
                ),
              if (enabled && free.isNotEmpty)
                PopupMenuButton<int>(
                  tooltip: s.add,
                  onSelected: (id) => onChanged([...selected, id]),
                  itemBuilder: (_) => [
                    for (final e in free)
                      PopupMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add,
                          size: 16,
                          color: Theme.of(context).colorScheme.accentText,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          s.add,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Theme.of(context).colorScheme.accentText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (selected.isEmpty && (!enabled || free.isEmpty))
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text('–', style: TextStyle(color: surfaces.muted)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
