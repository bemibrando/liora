import 'dart:math';

import 'package:flutter/widgets.dart';

import 'shape_painter.dart';

/// A short, happy burst of colorful shapes that float up and fade. Plays once.
class Celebration extends StatefulWidget {
  const Celebration({super.key, required this.colors, this.seed = 0});
  final List<Color> colors;
  final int seed;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..forward();
  late final List<_Piece> _pieces = _makePieces();

  List<_Piece> _makePieces() {
    final rng = Random(widget.seed);
    const shapes = ['circle', 'square', 'triangle'];
    return [
      for (var i = 0; i < 36; i++)
        _Piece(
          shape: shapes[rng.nextInt(shapes.length)],
          color: widget.colors[rng.nextInt(widget.colors.length)],
          x: rng.nextDouble(),
          drift: (rng.nextDouble() - 0.5) * 0.3,
          delay: rng.nextDouble() * 0.35,
          size: 24 + rng.nextDouble() * 28,
          spin: (rng.nextDouble() - 0.5) * 6,
        ),
    ];
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: _CelebrationPainter(_pieces, _c.value),
          ),
        ),
      );
}

class _Piece {
  const _Piece({
    required this.shape,
    required this.color,
    required this.x,
    required this.drift,
    required this.delay,
    required this.size,
    required this.spin,
  });
  final String shape;
  final Color color;
  final double x, drift, delay, size, spin;
}

class _CelebrationPainter extends CustomPainter {
  _CelebrationPainter(this.pieces, this.t);
  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      // Rise from the bottom with an easing curve, sway, and fade at the end.
      final rise = Curves.easeOutCubic.transform(local);
      final pos = Offset(
        (p.x + p.drift * rise + 0.03 * sin(local * 9 + p.x * 6)) * size.width,
        size.height * (1.08 - 1.0 * rise),
      );
      final opacity = local < 0.75 ? 1.0 : (1 - (local - 0.75) / 0.25);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.spin * local);
      final box = Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size);
      canvas.drawPath(ShapePainter.pathFor(p.shape, box),
          Paint()..color = p.color.withValues(alpha: opacity));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CelebrationPainter old) => old.t != t;
}
