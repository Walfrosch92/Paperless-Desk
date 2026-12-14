import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../design/theme.dart';

/// Bildmarke „Paperless Desk“: ein Dokument mit Eselsohr steht auf einer
/// Schreibtischplatte (Perspektive), daneben ein Funke für die KI.
/// Abgerundetes Quadrat im Tinten-Grün der App.
class AppMark extends StatelessWidget {
  final double size;
  const AppMark({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MarkPainter());
}

const _mint = Color(0xFF9FDCC6);

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Offset.zero & size;
    final bg = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.23));
    canvas.drawRRect(
      bg,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3F8C76), kSeed, Color(0xFF214F42)],
          stops: [0, 0.6, 1],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipRRect(bg);

    // Schreibtischplatte: Trapez in Perspektive, darunter die Kante.
    final top = s * 0.70, bottom = s * 0.80;
    final desk = Path()
      ..moveTo(s * 0.20, top)
      ..lineTo(s * 0.80, top)
      ..lineTo(s * 0.94, bottom)
      ..lineTo(s * 0.06, bottom)
      ..close();
    canvas.drawPath(desk, Paint()..color = _mint.withValues(alpha: 0.55));
    final edge = Rect.fromLTRB(s * 0.06, bottom, s * 0.94, bottom + s * 0.05);
    canvas.drawRRect(
        RRect.fromRectAndCorners(edge,
            bottomLeft: Radius.circular(s * 0.02), bottomRight: Radius.circular(s * 0.02)),
        Paint()..color = _mint.withValues(alpha: 0.85));

    // Schatten des Blatts auf der Platte.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(s * 0.47, top + s * 0.035), width: s * 0.44, height: s * 0.05),
      Paint()..color = const Color(0xFF173B31).withValues(alpha: 0.35),
    );

    // Dokument mit Eselsohr, steht auf der Platte.
    final w = s * 0.38, h = s * 0.50, ear = s * 0.11, r = s * 0.04;
    final x = s * 0.28, y = top + s * 0.02 - h;
    final page = Path()
      ..moveTo(x + r, y)
      ..lineTo(x + w - ear, y)
      ..lineTo(x + w, y + ear)
      ..lineTo(x + w, y + h - r)
      ..quadraticBezierTo(x + w, y + h, x + w - r, y + h)
      ..lineTo(x + r, y + h)
      ..quadraticBezierTo(x, y + h, x, y + h - r)
      ..lineTo(x, y + r)
      ..quadraticBezierTo(x, y, x + r, y)
      ..close();
    canvas.drawPath(page, Paint()..color = Colors.white);
    // Eselsohr
    final fold = Path()
      ..moveTo(x + w - ear, y)
      ..lineTo(x + w - ear, y + ear - r * 0.5)
      ..quadraticBezierTo(x + w - ear, y + ear, x + w - ear + r * 0.5, y + ear)
      ..lineTo(x + w, y + ear)
      ..close();
    canvas.drawPath(fold, Paint()..color = const Color(0xFFCFE8DF));

    // Zeilen
    final line = Paint()
      ..color = kSeed.withValues(alpha: 0.6)
      ..strokeWidth = s * 0.034
      ..strokeCap = StrokeCap.round;
    final lx = x + w * 0.2;
    for (var i = 0; i < 3; i++) {
      final ly = y + h * (0.40 + i * 0.17);
      final lw = i == 2 ? w * 0.34 : w * 0.6;
      canvas.drawLine(Offset(lx, ly), Offset(lx + lw, ly), line);
    }

    // Funke (KI) oben rechts.
    _sparkle(canvas, Offset(s * 0.76, s * 0.25), s * 0.095, _mint);
    _sparkle(canvas, Offset(s * 0.85, s * 0.42), s * 0.045, _mint.withValues(alpha: 0.8));
    canvas.restore();
  }

  void _sparkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 - math.pi / 2;
      final tip = c + Offset(math.cos(a), math.sin(a)) * r;
      final a2 = a + math.pi / 4;
      final waist = c + Offset(math.cos(a2), math.sin(a2)) * r * 0.24;
      if (i == 0) {
        p.moveTo(tip.dx, tip.dy);
      } else {
        p.lineTo(tip.dx, tip.dy);
      }
      p.lineTo(waist.dx, waist.dy);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
