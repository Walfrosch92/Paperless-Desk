import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/models.dart';
import '../core/api/paperless_client.dart';
import '../core/state/session.dart';
import '../design/theme.dart';
import '../l10n/strings.dart';

/// Fokus des Hauptfensters – Tastaturkürzel kommen hier an. Nach Klicks in
/// die Liste dorthin zurück, damit Pfeiltasten/J/K/E wirken.
final shellFocus = FocusNode(debugLabel: 'shell');

/// ⌘ auf dem Mac, Strg unter Windows.
bool get isMac => Platform.isMacOS;
String get modKey => isMac ? '⌘' : 'Strg+';

bool isPrimaryModifierPressed() {
  final k = HardwareKeyboard.instance;
  return isMac ? k.isMetaPressed : k.isControlPressed;
}

/// Tippt der Benutzer gerade in ein Textfeld? Dann keine Ein-Tasten-Kürzel.
bool isTyping() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return false;
  if (ctx.widget is EditableText) return true;
  return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
}

String formatDate(BuildContext context, DateTime? d) {
  if (d == null) return '–';
  return DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
      .format(d);
}

String formatDateTime(BuildContext context, DateTime? d) {
  if (d == null) return '–';
  final tag = Localizations.localeOf(context).toLanguageTag();
  return '${DateFormat.yMMMd(tag).format(d)}, ${DateFormat.Hm(tag).format(d)}';
}

String errorText(S s, Object e) {
  final ex = ApiException.from(e);
  final base = switch (ex.kind) {
    ApiErrorKind.unreachable => s.errUnreachable,
    ApiErrorKind.unauthorized => s.errUnauthorized,
    ApiErrorKind.forbidden => s.errForbidden,
    ApiErrorKind.notFound => s.errNotFound,
    ApiErrorKind.notPaperless => s.errNotPaperless,
    ApiErrorKind.certificate => s.errCertificate,
    ApiErrorKind.timeout => s.errTimeout,
    ApiErrorKind.server => s.errServer,
    ApiErrorKind.aiDisabled => s.errAiDisabled,
    ApiErrorKind.other => s.errOther,
  };
  if (ex.detail.isEmpty || ex.kind == ApiErrorKind.unreachable) return base;
  return '$base\n${ex.detail}';
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? scheme.error : null,
      duration: Duration(seconds: error ? 6 : 3),
    ));
}

Future<bool> confirm(BuildContext context,
    {required String title,
    required String message,
    required String action,
    bool destructive = false}) async {
  final s = context.s;
  final scheme = Theme.of(context).colorScheme;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Text(message)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.cancel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error, foregroundColor: scheme.onError)
              : null,
          onPressed: () => Navigator.pop(c, true),
          autofocus: true,
          child: Text(action),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Farbige Tag-Pille in der Farbe vom Server.
class TagChip extends StatelessWidget {
  final Tag tag;
  final bool small;
  final VoidCallback? onDeleted;
  final VoidCallback? onTap;
  final bool outlined;

  const TagChip(this.tag,
      {super.key, this.small = false, this.onDeleted, this.onTap, this.outlined = false});

  @override
  Widget build(BuildContext context) {
    final fg = outlined ? tag.color : onColor(tag.color);
    final size = small ? 11.0 : 12.0;
    return Material(
      color: outlined ? tag.color.withValues(alpha: 0.10) : tag.color,
      shape: StadiumBorder(
          side: outlined ? BorderSide(color: tag.color.withValues(alpha: 0.6)) : BorderSide.none),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.only(
              left: small ? 7 : 9,
              right: onDeleted != null ? 3 : (small ? 7 : 9),
              top: small ? 1 : 3,
              bottom: small ? 1 : 3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (outlined) ...[
              Icon(Icons.add, size: size + 2, color: fg),
              const SizedBox(width: 2),
            ],
            Text(tag.name,
                style: TextStyle(
                    fontSize: size, color: fg, fontWeight: FontWeight.w500, height: 1.3)),
            if (onDeleted != null)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: onDeleted,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.close, size: size + 2, color: fg),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Vorschaubild eines Dokuments (mit Token).
class DocThumb extends ConsumerWidget {
  final int id;
  final double width;
  final double height;
  final double radius;

  const DocThumb(this.id,
      {super.key, required this.width, required this.height, this.radius = 4});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(clientProvider);
    final surfaces = Surfaces.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: surfaces.canvas,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: surfaces.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        client.thumbUrl(id),
        headers: client.imageHeaders,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        cacheWidth: (width * dpr).round(),
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Icon(Icons.description_outlined,
            size: width * 0.4, color: surfaces.muted),
        frameBuilder: (_, child, frame, sync) => AnimatedOpacity(
          opacity: frame == null && !sync ? 0 : 1,
          duration: const Duration(milliseconds: 180),
          child: child,
        ),
      ),
    );
  }
}

/// Kleine Überschrift über Abschnitten (Seitenleiste, Inspektor).
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 8, 4),
        child: Row(children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall),
          ),
          ?trailing,
        ]),
      );
}

/// Leerer Zustand / Hinweis mit Symbol.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState(
      {super.key, required this.icon, required this.title, this.message, this.action});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final surfaces = Surfaces.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44, color: surfaces.muted.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            Text(title, style: t.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!,
                  style: t.bodyMedium?.copyWith(color: surfaces.muted),
                  textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      ),
    );
  }
}

/// Kompakter Symbol-Knopf mit Tooltip (Werkzeugleisten).
class ToolButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;
  final Color? color;

  const ToolButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      this.onPressed,
      this.active = false,
      this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 19),
        color: color ?? (active ? scheme.accentText : null),
        style: IconButton.styleFrom(
          minimumSize: const Size(32, 32),
          padding: const EdgeInsets.all(6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          backgroundColor: active ? scheme.accentText.withValues(alpha: 0.12) : null,
        ),
      ),
    );
  }
}
