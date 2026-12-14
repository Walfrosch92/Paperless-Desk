import 'dart:io';

import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// Designsystem „Paperless Desk“
//
// Leitidee: ruhige Werkbank – die Dokumente sind der Inhalt, die Oberfläche
// tritt zurück. Ein gedecktes Tinten-Grün als Akzent, viel neutrale Fläche,
// Systemschriften (SF Pro / Segoe UI Variable), kompakte Dichte wie bei
// Desktop-Programmen üblich.
//
// Flächen (hell → dunkel identisch aufgebaut):
//   sidebar   – Seitenleiste, leicht abgesetzt
//   list      – Dokumentliste
//   canvas    – Hintergrund hinter der PDF-Vorschau (Seiten heben sich ab)
//   inspector – Metadaten rechts
// ---------------------------------------------------------------------------

const kSeed = Color(0xFF2F6B5A);

/// Höhe der transparenten Titelleiste unter macOS (Ampel-Knöpfe). Darin
/// liegt nichts Anklickbares – macOS fängt dort Klicks zum Verschieben ab.
final double kTitlebarInset = Platform.isMacOS ? 28 : 0;

const kRadius = 10.0;
const kSidebarWidth = 236.0;
const kSlimSidebarWidth = 60.0;
const kInspectorWidth = 340.0;

@immutable
class Surfaces extends ThemeExtension<Surfaces> {
  final Color sidebar;
  final Color list;
  final Color canvas;
  final Color inspector;
  final Color hairline;
  final Color selection;
  final Color selectionText;
  final Color muted;

  const Surfaces({
    required this.sidebar,
    required this.list,
    required this.canvas,
    required this.inspector,
    required this.hairline,
    required this.selection,
    required this.selectionText,
    required this.muted,
  });

  static Surfaces of(BuildContext context) =>
      Theme.of(context).extension<Surfaces>()!;

  @override
  Surfaces copyWith() => this;

  @override
  Surfaces lerp(Surfaces? other, double t) {
    if (other == null) return this;
    return Surfaces(
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      list: Color.lerp(list, other.list, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      inspector: Color.lerp(inspector, other.inspector, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      selection: Color.lerp(selection, other.selection, t)!,
      selectionText: Color.lerp(selectionText, other.selectionText, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
    );
  }
}

ThemeData buildTheme(Brightness brightness, {Color? seed}) {
  final dark = brightness == Brightness.dark;
  final accent = seed ?? kSeed;
  final custom = seed != null && seed != kSeed;
  // Neutrale Flächen leicht in Richtung Designfarbe tönen.
  Color tint(Color base, double a) => custom ? Color.alphaBlend(accent.withValues(alpha: a), base) : base;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
  );

  final surfaces = dark
      ? Surfaces(
          sidebar: tint(const Color(0xFF1B1E1D), 0.03),
          list: const Color(0xFF202322),
          canvas: const Color(0xFF151716),
          inspector: const Color(0xFF202322),
          hairline: const Color(0xFF323634),
          selection: scheme.primaryContainer,
          selectionText: scheme.onPrimaryContainer,
          muted: const Color(0xFF9AA29E),
        )
      : Surfaces(
          sidebar: tint(const Color(0xFFF1F3F1), 0.03),
          list: Colors.white,
          canvas: const Color(0xFFE6E9E7),
          inspector: const Color(0xFFFBFCFB),
          hairline: const Color(0xFFDDE1DE),
          selection: custom ? Color.alphaBlend(accent.withValues(alpha: 0.18), Colors.white) : const Color(0xFFD9ECE4),
          selectionText: custom ? scheme.onPrimaryContainer : const Color(0xFF16453A),
          muted: const Color(0xFF66706B),
        );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    visualDensity: VisualDensity.compact,
    scaffoldBackgroundColor: surfaces.list,
    splashFactory: NoSplash.splashFactory,
    extensions: [surfaces],
  );

  final text = base.textTheme;
  return base.copyWith(
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 20),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
      titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 13),
      bodySmall: text.bodySmall?.copyWith(fontSize: 12, color: surfaces.muted),
      labelSmall: text.labelSmall?.copyWith(
          fontSize: 11, letterSpacing: 0.4, fontWeight: FontWeight.w600,
          color: surfaces.muted),
    ),
    dividerTheme: DividerThemeData(color: surfaces.hairline, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: dark ? const Color(0xFF2A2E2C) : const Color(0xFFF3F5F4),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: surfaces.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: surfaces.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide(color: surfaces.hairline),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: dark ? const Color(0xFF242826) : Colors.white,
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 500),
      textStyle: TextStyle(fontSize: 12, color: scheme.onInverseSurface),
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(6),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      width: 420,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    scrollbarTheme: const ScrollbarThemeData(
      thickness: WidgetStatePropertyAll(6),
      radius: Radius.circular(3),
    ),
  );
}

/// Lesbare Textfarbe auf einer Tag-Farbe.
Color onColor(Color c) =>
    c.computeLuminance() > 0.45 ? const Color(0xFF1A1C1B) : Colors.white;
