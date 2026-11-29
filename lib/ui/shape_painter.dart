import 'dart:math';

import 'package:flutter/widgets.dart';

/// Draws one shape filling its box, with a darker 4 dp outline for contrast
/// (ADR-001 §6). No image assets.
class ShapePainter extends CustomPainter {
  const ShapePainter(this.shape, this.color);

  final String shape;
  final Color color;

  static const double outline = 4;

  static Color darker(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness * 0.62).clamp(0.0, 1.0)).toColor();
  }

  static Path pathFor(String shape, Rect box) {
    final r = box.deflate(outline / 2);
    switch (shape) {
      case 'circle':
        return Path()..addOval(r);
      case 'square':
        return Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide * 0.08)));
      case 'triangle':
        // Equilateral, as large as fits, resting on the bottom of the box.
        final side = min(r.width, r.height / (sqrt(3) / 2));
        final h = side * sqrt(3) / 2;
        final bottom = r.center.dy + h / 2;
        return Path()
          ..moveTo(r.center.dx, bottom - h)
          ..lineTo(r.center.dx + side / 2, bottom)
          ..lineTo(r.center.dx - side / 2, bottom)
          ..close();
      default:
        return Path()..addOval(r);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = pathFor(shape, Offset.zero & size);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
        path,
        Paint()
          ..color = darker(color)
          ..style = PaintingStyle.stroke
          ..strokeWidth = outline
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(ShapePainter old) => old.shape != shape || old.color != color;
}

/// A paint splash used to introduce a color (not a shape, so it is never
/// mistaken for a circle).
class SplashPainter extends CustomPainter {
  const SplashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final base = size.shortestSide / 2 * 0.82;
    final path = Path();
    const points = 120;
    for (var i = 0; i <= points; i++) {
      final a = 2 * pi * i / points;
      final wobble = 1 + 0.10 * sin(7 * a) + 0.05 * sin(3 * a + 1);
      final p = c + Offset(cos(a), sin(a)) * base * wobble;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
    // A few drops around the splash.
    for (final (angle, dist, r) in const [(0.4, 1.12, 0.07), (2.2, 1.15, 0.05), (3.9, 1.1, 0.06), (5.3, 1.14, 0.045)]) {
      canvas.drawCircle(c + Offset(cos(angle), sin(angle)) * base * dist, base * r, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(SplashPainter old) => old.color != color;
}
