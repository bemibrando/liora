import 'dart:math';

import 'package:flutter/widgets.dart';

import '../style/tokens.dart';

/// Placeholder art for the class, drawn in code (no new package) in the
/// liora-visual-style look: flat fills, one highlight, nothing thinner than
/// the brush. Luz delivers the final art; it replaces these painters.

/// A darker shade of [c] for outlines (never black).
Color darker(Color c, [double amount = 0.22]) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness - amount).clamp(0.0, 1.0)).toColor();
}

/// A lesson shape: fill, a one-brush outline in a darker shade, one highlight.
class LessonShapePainter extends CustomPainter {
  const LessonShapePainter(this.shape, this.color);
  final String shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const b = LioraTokens.brush;
    final r = (Offset.zero & size).deflate(b / 2);
    final path = switch (shape) {
      'square' => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.12))),
      'triangle' => Path()
        ..moveTo(r.center.dx, r.top)
        ..lineTo(r.right, r.bottom)
        ..lineTo(r.left, r.bottom)
        ..close(),
      _ => Path()..addOval(r),
    };
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
        path,
        Paint()
          ..color = darker(color)
          ..style = PaintingStyle.stroke
          ..strokeWidth = b
          ..strokeJoin = StrokeJoin.round);
    final hl = Rect.fromCenter(
        center: Offset(size.width * 0.34, size.height * 0.3),
        width: size.width * 0.2,
        height: size.height * 0.12);
    canvas.save();
    canvas.translate(hl.center.dx, hl.center.dy);
    canvas.rotate(-0.6);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: hl.width, height: hl.height),
        Paint()..color = LioraTokens.surface.withValues(alpha: 0.55));
    canvas.restore();
  }

  @override
  bool shouldRepaint(LessonShapePainter old) => old.shape != shape || old.color != color;
}

enum CharacterPose { idle, wave, cheer }

/// The child's animal: a round placeholder cat (original, not traced), with
/// dot eyes and a sparkle, blush and a small smile.
class CharacterPainter extends CustomPainter {
  const CharacterPainter(this.pose);
  final CharacterPose pose;

  static const _body = LioraTokens.purple100;
  static const _bodyDeep = LioraTokens.purple500;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final outline = Paint()
      ..color = _bodyDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = LioraTokens.brush2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [LioraTokens.surface, _body])
          .createShader(Offset.zero & s);

    // Arms (behind the body).
    void arm(double side, bool up) {
      final shoulder = Offset(w * (0.5 + side * 0.3), h * 0.66);
      final hand = up
          ? Offset(w * (0.5 + side * 0.46), h * 0.36)
          : Offset(w * (0.5 + side * 0.4), h * 0.82);
      final p = Path()
        ..moveTo(shoulder.dx, shoulder.dy)
        ..lineTo(hand.dx, hand.dy);
      canvas.drawPath(p, Paint()
        ..color = _bodyDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.12 + LioraTokens.brush2
        ..strokeCap = StrokeCap.round);
      canvas.drawPath(p, Paint()
        ..color = _body
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.12
        ..strokeCap = StrokeCap.round);
    }

    arm(-1, pose == CharacterPose.cheer);
    arm(1, pose != CharacterPose.idle);

    // Ears.
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(w * (0.5 + side * 0.12), h * 0.2)
        ..quadraticBezierTo(w * (0.5 + side * 0.36), h * 0.0, w * (0.5 + side * 0.36), h * 0.3)
        ..close();
      canvas.drawPath(ear, fill);
      canvas.drawPath(ear, outline);
    }
    // Body: one round blob.
    final body = Rect.fromLTWH(w * 0.12, h * 0.14, w * 0.76, h * 0.82);
    canvas.drawOval(body, fill);
    canvas.drawOval(body, outline);
    // Highlight.
    canvas.drawOval(Rect.fromLTWH(w * 0.26, h * 0.24, w * 0.16, h * 0.08),
        Paint()..color = LioraTokens.surface.withValues(alpha: 0.8));
    // Eyes with a sparkle.
    for (final side in [-1.0, 1.0]) {
      final c = Offset(w * (0.5 + side * 0.14), h * 0.46);
      canvas.drawCircle(c, w * 0.045, Paint()..color = LioraTokens.ink);
      canvas.drawCircle(c.translate(-w * 0.014, -w * 0.016), max(LioraTokens.brush / 2, w * 0.014),
          Paint()..color = LioraTokens.surface);
      // Blush.
      canvas.drawOval(
          Rect.fromCenter(center: Offset(w * (0.5 + side * 0.25), h * 0.56), width: w * 0.12, height: w * 0.07),
          Paint()..color = LioraTokens.peach400.withValues(alpha: 0.7));
    }
    // Smile: open for wave and cheer.
    final mouth = Rect.fromCenter(center: Offset(w * 0.5, h * 0.55), width: w * 0.14, height: w * 0.1);
    if (pose == CharacterPose.idle) {
      canvas.drawArc(mouth, 0.2, pi - 0.4, false, Paint()
        ..color = LioraTokens.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = LioraTokens.brush
        ..strokeCap = StrokeCap.round);
    } else {
      canvas.drawArc(mouth, 0, pi, true, Paint()..color = LioraTokens.ink);
    }
  }

  @override
  bool shouldRepaint(CharacterPainter old) => old.pose != pose;
}

/// A round edge arrow: a soft disc with a chevron one brush-2 wide.
class ArrowPainter extends CustomPainter {
  const ArrowPainter({required this.left, required this.disc, required this.mark});
  final bool left;
  final Color disc, mark;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawCircle(s.center(Offset.zero), s.shortestSide / 2, Paint()..color = disc);
    final d = s.shortestSide * 0.16, c = s.center(Offset.zero), dir = left ? -1.0 : 1.0;
    final p = Path()
      ..moveTo(c.dx - dir * d * 0.6, c.dy - d * 1.2)
      ..lineTo(c.dx + dir * d * 0.6, c.dy)
      ..lineTo(c.dx - dir * d * 0.6, c.dy + d * 1.2);
    canvas.drawPath(p, Paint()
      ..color = mark
      ..style = PaintingStyle.stroke
      ..strokeWidth = LioraTokens.brush2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(ArrowPainter old) => old.left != left || old.disc != disc || old.mark != mark;
}

/// A music note (drawn, never text).
class NotePainter extends CustomPainter {
  const NotePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, paint = Paint()..color = color;
    canvas.drawOval(Rect.fromLTWH(w * 0.1, h * 0.66, w * 0.42, h * 0.3), paint);
    canvas.drawRect(Rect.fromLTWH(w * 0.42, h * 0.1, max(LioraTokens.brush, w * 0.1), h * 0.72), paint);
    final flag = Path()
      ..moveTo(w * 0.42, h * 0.1)
      ..quadraticBezierTo(w * 0.9, h * 0.18, w * 0.82, h * 0.44)
      ..quadraticBezierTo(w * 0.74, h * 0.3, w * 0.48, h * 0.3)
      ..close();
    canvas.drawPath(flag, paint);
  }

  @override
  bool shouldRepaint(NotePainter old) => old.color != color;
}

/// A 4-point sparkle with round tips.
class SparklePainter extends CustomPainter {
  const SparklePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.shortestSide / 2, k = r * 0.28;
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + k * 0.4, c.dy - k * 0.4, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + k * 0.4, c.dy + k * 0.4, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - k * 0.4, c.dy + k * 0.4, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - k * 0.4, c.dy - k * 0.4, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
    canvas.drawPath(p, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = LioraTokens.brush
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(SparklePainter old) => old.color != color;
}

/// Soft rays behind the celebration.
class RaysPainter extends CustomPainter {
  const RaysPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.shortestSide / 2;
    final paint = Paint()
      ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: c, radius: r));
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * pi / n;
      final p = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * cos(a - 0.12), c.dy + r * sin(a - 0.12))
        ..lineTo(c.dx + r * cos(a + 0.12), c.dy + r * sin(a + 0.12))
        ..close();
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(RaysPainter old) => old.color != color;
}

/// A day sticker: a round star in sun yellow with a darker outline.
class StickerPainter extends CustomPainter {
  const StickerPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.shortestSide / 2 - LioraTokens.brush;
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5, rr = i.isEven ? r : r * 0.5;
      final pt = Offset(c.dx + rr * cos(a), c.dy + rr * sin(a));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = LioraTokens.sun400);
    canvas.drawPath(p, Paint()
      ..color = LioraTokens.sun600
      ..style = PaintingStyle.stroke
      ..strokeWidth = LioraTokens.brush
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(StickerPainter old) => false;
}
