import 'package:material_ui/material_ui.dart';


/// Bildmarke „Paperless Desk“ – Abwandlung des Paperless-Uploader-Logos:
/// das weiße Blattpaar auf dunkelgrünem Grund, hier auf dem Bildschirm
/// eines Desktop-Monitors.
///
/// Im dunklen Erscheinungsbild: sehr dunkles Grün, Monitor und Blätter in Grau.
class AppMark extends StatelessWidget {
  final double size;

  /// null = folgt dem Erscheinungsbild der App.
  final Brightness? brightness;
  /// false = quadratisch ohne Ecken (Ebene für das macOS-Symbol).
  final bool rounded;
  const AppMark({super.key, this.size = 40, this.brightness, this.rounded = true});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
            (brightness ?? Theme.of(context).brightness) == Brightness.dark, rounded),
      );
}

/// Grün des Paperless Uploaders.
const _green = Color(0xFF1B5121);
const _desk = Color(0xFFB9DDBE);
const _deskDark = Color(0xFF7F8C84);
/// Blätter im dunklen Erscheinungsbild: Grau statt Weiß.
const _leafDark = Color(0xFFB4BEB8);

class _MarkPainter extends CustomPainter {
  final bool dark;
  final bool rounded;
  _MarkPainter(this.dark, this.rounded);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Offset.zero & size;
    final bg = RRect.fromRectAndRadius(rect, Radius.circular(rounded ? s * 0.11 : 0));
    canvas.drawRRect(
      bg,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF123A1A), Color(0xFF0C2912), Color(0xFF071A0B)]
              : const [Color(0xFF256B2D), _green, Color(0xFF143D18)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipRRect(bg);

    // Monitor: heller Rahmen, dunkler Bildschirm, Fuß.
    final frame = RRect.fromRectAndRadius(
        Rect.fromLTRB(s * 0.13, s * 0.17, s * 0.87, s * 0.69), Radius.circular(s * 0.05));
    final deskColor = dark ? _deskDark : _desk;
    canvas.drawRRect(frame, Paint()..color = deskColor);
    final screen = RRect.fromRectAndRadius(
        Rect.fromLTRB(s * 0.17, s * 0.21, s * 0.83, s * 0.65), Radius.circular(s * 0.025));
    canvas.drawRRect(screen, Paint()..color = dark ? const Color(0xFF051208) : const Color(0xFF143D18));
    final stand = Paint()..color = deskColor;
    canvas.drawPath(
        Path()
          ..moveTo(s * 0.44, s * 0.69)
          ..lineTo(s * 0.56, s * 0.69)
          ..lineTo(s * 0.58, s * 0.79)
          ..lineTo(s * 0.42, s * 0.79)
          ..close(),
        stand);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(s * 0.30, s * 0.78, s * 0.70, s * 0.83), Radius.circular(s * 0.025)),
        stand);

    // Blattpaar des Uploaders, verkleinert auf dem Bildschirm.
    canvas.save();
    canvas.translate(s * 0.50, s * 0.43);
    canvas.scale(0.66);
    canvas.translate(-s * 0.52, -s * 0.455);
    final white = Paint()..color = dark ? _leafDark : Colors.white;
    // Fußpunkt des Stiels auf der Platte.
    final foot = Offset(s * 0.37, s * 0.76);

    // Großes Blatt: vom Stielansatz schräg nach oben rechts.
    final b0 = Offset(s * 0.43, s * 0.62);
    final tip = Offset(s * 0.77, s * 0.15);
    final big = Path()
      ..moveTo(b0.dx, b0.dy)
      ..cubicTo(s * 0.33, s * 0.48, s * 0.42, s * 0.36, s * 0.55, s * 0.29)
      ..cubicTo(s * 0.66, s * 0.23, s * 0.74, s * 0.21, tip.dx, tip.dy)
      ..cubicTo(s * 0.80, s * 0.30, s * 0.78, s * 0.45, s * 0.68, s * 0.54)
      ..cubicTo(s * 0.60, s * 0.61, s * 0.50, s * 0.64, b0.dx, b0.dy)
      ..close();
    canvas.drawPath(big, white);

    // Kleines Blatt links.
    final c0 = Offset(s * 0.375, s * 0.655);
    final small = Path()
      ..moveTo(c0.dx, c0.dy)
      ..cubicTo(s * 0.27, s * 0.61, s * 0.22, s * 0.52, s * 0.27, s * 0.40)
      ..cubicTo(s * 0.33, s * 0.47, s * 0.40, s * 0.54, c0.dx, c0.dy)
      ..close();
    canvas.drawPath(small, white);
    // Mittelrippe im kleinen Blatt (Grün auf Weiß).
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.36, s * 0.615)
        ..quadraticBezierTo(s * 0.34, s * 0.53, s * 0.30, s * 0.47),
      Paint()
        ..color = dark ? const Color(0xFF0C2912) : _green
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.012
        ..strokeCap = StrokeCap.round,
    );

    // Stiel: vom Fuß zu beiden Blättern.
    final stem = Paint()
      ..color = dark ? _leafDark : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.028
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(foot, b0, stem);
    canvas.drawLine(Offset(s * 0.396, s * 0.70), c0, stem);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) => old.dark != dark;
}
