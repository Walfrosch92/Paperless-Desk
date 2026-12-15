// Rendert die Bildmarke als App-Symbol (PNG 1024 px):
//   flutter test tool/icon/render_icon_test.dart
// Danach: tool/icon/make_icons.sh (erzeugt .icns und .ico)
// Außerdem: einfarbiges Menüleisten-Symbol (Vorlage, 18 pt) für macOS.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:paperless_desk/features/setup/app_mark.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> render(WidgetTester tester, String path,
    {required double inset, bool shadow = false, Brightness brightness = Brightness.light, bool rounded = true}) async {
  final key = GlobalKey();
  await tester.pumpWidget(Center(
    child: RepaintBoundary(
      key: key,
      child: SizedBox(
        width: 1024,
        height: 1024,
        child: Padding(
          padding: EdgeInsets.all(inset),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(rounded ? (1024 - 2 * inset) * 0.23 : 0),
              boxShadow: shadow
                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 28, offset: const Offset(0, 12))]
                  : null,
            ),
            child: AppMark(size: 1024 - 2 * inset, brightness: brightness, rounded: rounded),
          ),
        ),
      ),
    ),
  ));
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    return image.toByteData(format: ui.ImageByteFormat.png);
  });
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('App-Symbol rendern', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    // macOS: Raster von Big Sur (824 px Körper, Schatten).
    await render(tester, 'tool/icon/icon_macos.png', inset: 100);
    // macOS 26+: randlose Ebenen für Icon Composer (hell/dunkel), das System rundet selbst.
    await render(tester, 'macos/Runner/AppIcon.icon/Assets/light.png', inset: 0, rounded: false);
    await render(tester, 'macos/Runner/AppIcon.icon/Assets/dark.png', inset: 0, rounded: false, brightness: Brightness.dark);
    // Windows: fast randlos.
    await render(tester, 'tool/icon/icon_windows.png', inset: 24);
  });

  testWidgets('Menüleisten-Symbol rendern', (tester) async {
    tester.view.physicalSize = const Size(200, 200);
    tester.view.devicePixelRatio = 1;
    const dir = 'macos/Runner/Assets.xcassets/TrayIcon.imageset';
    for (final (px, name) in [(18, 'tray_18.png'), (36, 'tray_36.png'), (54, 'tray_54.png')]) {
      final key = GlobalKey();
      await tester.pumpWidget(Center(
        child: RepaintBoundary(
          key: key,
          child: CustomPaint(size: Size.square(px.toDouble()), painter: _TemplateMark()),
        ),
      ));
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage();
        return image.toByteData(format: ui.ImageByteFormat.png);
      });
      File('$dir/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    }
  });
}

/// Bildmarke einfarbig (schwarz auf transparent): Monitor mit Blattpaar.
/// macOS färbt Vorlagen selbst passend zur Menüleiste ein.
class _TemplateMark extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final black = Paint()..color = const Color(0xFF000000);
    canvas.saveLayer(Offset.zero & size, Paint());
    // Monitorrahmen: volle Fläche, Bildschirm ausgestanzt.
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(s * 0.03, s * 0.08, s * 0.97, s * 0.74), Radius.circular(s * 0.10)),
        black);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(s * 0.12, s * 0.17, s * 0.88, s * 0.65), Radius.circular(s * 0.04)),
        Paint()..blendMode = BlendMode.clear);
    // Fuß.
    canvas.drawPath(
        Path()
          ..moveTo(s * 0.42, s * 0.74)
          ..lineTo(s * 0.58, s * 0.74)
          ..lineTo(s * 0.61, s * 0.86)
          ..lineTo(s * 0.39, s * 0.86)
          ..close(),
        black);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(s * 0.25, s * 0.85, s * 0.75, s * 0.94), Radius.circular(s * 0.045)),
        black);
    // Blattpaar auf dem Bildschirm (Formen wie in AppMark).
    canvas.save();
    canvas.translate(s * 0.50, s * 0.41);
    canvas.scale(0.78);
    canvas.translate(-s * 0.52, -s * 0.455);
    final big = Path()
      ..moveTo(s * 0.43, s * 0.62)
      ..cubicTo(s * 0.33, s * 0.48, s * 0.42, s * 0.36, s * 0.55, s * 0.29)
      ..cubicTo(s * 0.66, s * 0.23, s * 0.74, s * 0.21, s * 0.77, s * 0.15)
      ..cubicTo(s * 0.80, s * 0.30, s * 0.78, s * 0.45, s * 0.68, s * 0.54)
      ..cubicTo(s * 0.60, s * 0.61, s * 0.50, s * 0.64, s * 0.43, s * 0.62)
      ..close();
    canvas.drawPath(big, black);
    final small = Path()
      ..moveTo(s * 0.375, s * 0.655)
      ..cubicTo(s * 0.27, s * 0.61, s * 0.22, s * 0.52, s * 0.27, s * 0.40)
      ..cubicTo(s * 0.33, s * 0.47, s * 0.40, s * 0.54, s * 0.375, s * 0.655)
      ..close();
    canvas.drawPath(small, black);
    final stem = Paint()
      ..color = const Color(0xFF000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s * 0.38, s * 0.74), Offset(s * 0.43, s * 0.62), stem);
    canvas.drawLine(Offset(s * 0.396, s * 0.70), Offset(s * 0.375, s * 0.655), stem);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
