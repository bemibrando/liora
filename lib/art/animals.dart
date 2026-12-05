import 'dart:math';

import 'package:flutter/widgets.dart';

import '../profiles/child_profile.dart';
import '../theme/tokens.dart';
import 'svg_path.dart';

// Placeholder characters, drawn from the board-approved preview v6 (LIO-17).
// The animal colours are Luz's art, not UI tokens (ADR-003 §5); Luz makes the
// final art. Face colours use the tokens (ink, peach blush, white sparkle).

class _AnimalColors {
  const _AnimalColors(this.light, this.base, this.ear, this.belly, this.foot);
  final Color light, base, ear, belly, foot;
}

const _colors = {
  Animal.cat: _AnimalColors(Color(0xFFC9B6FF), Color(0xFF7B4DFF), Color(0xFFFFD6E5), Color(0xFFEDE5FF), Color(0xFF5A2FD6)),
  Animal.bear: _AnimalColors(Color(0xFFFFD0C4), Color(0xFFFF9B85), Color(0xFFFFE9E2), Color(0xFFFFE9E2), Color(0xFFE0735C)),
  Animal.rabbit: _AnimalColors(Color(0xFFFFF0F6), Color(0xFFFFB8D2), Color(0xFFFF9B85), Color(0xFFFFFFFF), Color(0xFFF08AB0)),
  Animal.frog: _AnimalColors(Color(0xFF9EF0D3), Color(0xFF2FD3A0), Color(0xFFFFFFFF), Color(0xFFD8F8EC), Color(0xFF16A87C)),
  Animal.fox: _AnimalColors(Color(0xFFFFD98A), Color(0xFFF2A900), Color(0xFFFFF1C9), Color(0xFFFFF1C9), Color(0xFFC98800)),
  Animal.owl: _AnimalColors(Color(0xFFA6E0FF), Color(0xFF45B3FF), Color(0xFFEDE5FF), Color(0xFFE6F6FF), Color(0xFF1E8FE0)),
};

/// Mouth inside (art colour from the preview).
const _tongue = Color(0xFFFF7A92);

enum Pose { idle, wave, sleep }

/// Shapes in view-box units.
sealed class _Shape {
  const _Shape();
}

class _Ellipse extends _Shape {
  const _Ellipse(this.cx, this.cy, this.rx, this.ry, {this.rotate = 0});
  final double cx, cy, rx, ry, rotate;
}

class _PathShape extends _Shape {
  const _PathShape(this.d);
  final String d;
}

enum _Paint { body, ear, belly, foot, ink, white, blush, tongue, beak, mane }

class _Piece {
  const _Piece(this.shape, this.paint, {this.opacity = 1, this.stroke = false});
  final _Shape shape;
  final _Paint paint;
  final double opacity;
  final bool stroke;
}

_Piece _c(double cx, double cy, double r, _Paint p, {double opacity = 1}) =>
    _Piece(_Ellipse(cx, cy, r, r), p, opacity: opacity);
_Piece _e(double cx, double cy, double rx, double ry, _Paint p, {double rotate = 0, double opacity = 1}) =>
    _Piece(_Ellipse(cx, cy, rx, ry, rotate: rotate), p, opacity: opacity);
_Piece _p(String d, _Paint p, {bool stroke = false}) => _Piece(_PathShape(d), p, stroke: stroke);

List<_Piece> _miniEars(Animal a) => switch (a) {
      Animal.cat => [_p('M20 44 Q16 8 40 24 Z', _Paint.body), _p('M80 44 Q84 8 60 24 Z', _Paint.body)],
      Animal.bear => [_c(24, 28, 13, _Paint.body), _c(76, 28, 13, _Paint.body)],
      Animal.rabbit => [_e(38, 20, 9, 18, _Paint.body), _e(62, 20, 9, 18, _Paint.body)],
      Animal.frog => [_c(30, 28, 15, _Paint.body), _c(70, 28, 15, _Paint.body)],
      Animal.fox => [_p('M16 50 Q12 8 40 26 Z', _Paint.body), _p('M84 50 Q88 8 60 26 Z', _Paint.body)],
      Animal.owl => [_p('M22 40 Q20 14 40 26 Z', _Paint.body), _p('M78 40 Q80 14 60 26 Z', _Paint.body)],
    };

/// The mini head (100 × 100): fewer details for small sizes (style §1.1).
List<_Piece> _mini(Animal a) => [
      ..._miniEars(a),
      _c(50, 58, 38, _Paint.body),
      _e(38, 40, 10, 6, _Paint.white, rotate: -25, opacity: .4),
      _e(37, 56, 6, 8, _Paint.ink),
      _e(63, 56, 6, 8, _Paint.ink),
      _e(25, 70, 8, 6, _Paint.blush),
      _e(75, 70, 8, 6, _Paint.blush),
      _p('M41 72 Q50 81 59 72', _Paint.ink, stroke: true),
    ];

List<_Piece> _bodyEars(Animal a) => switch (a) {
      Animal.cat => [
          _p('M44 74 Q40 22 70 44 Z', _Paint.body), _p('M156 74 Q160 22 130 44 Z', _Paint.body),
          _p('M52 62 Q50 38 66 50 Z', _Paint.ear), _p('M148 62 Q150 38 134 50 Z', _Paint.ear),
        ],
      Animal.bear => [
          _c(52, 56, 22, _Paint.body), _c(148, 56, 22, _Paint.body),
          _c(52, 56, 11, _Paint.ear), _c(148, 56, 11, _Paint.ear),
        ],
      Animal.rabbit => [
          _e(76, 30, 16, 40, _Paint.body, rotate: -10), _e(124, 30, 16, 40, _Paint.body, rotate: 10),
          _e(76, 32, 7, 26, _Paint.ear, rotate: -10), _e(124, 32, 7, 26, _Paint.ear, rotate: 10),
        ],
      Animal.frog => [_c(64, 58, 26, _Paint.body), _c(136, 58, 26, _Paint.body)],
      Animal.fox => [
          _p('M40 82 Q34 20 78 46 Z', _Paint.body), _p('M160 82 Q166 20 122 46 Z', _Paint.body),
          _p('M50 66 Q48 38 70 52 Z', _Paint.ear), _p('M150 66 Q152 38 130 52 Z', _Paint.ear),
        ],
      Animal.owl => [_p('M50 70 Q46 34 76 50 Z', _Paint.body), _p('M150 70 Q154 34 124 50 Z', _Paint.body)],
    };

/// The full character (200 × 230), as the preview's `animalBody`.
List<_Piece> _body(Animal a, Pose pose) {
  final eyeY = a == Animal.frog ? 62.0 : 120.0;
  final eyeX = a == Animal.frog ? [64.0, 136.0] : [74.0, 126.0];
  _Piece arm(int side, bool up) {
    final x = side < 0 ? 26.0 : 174.0, y = up ? 92.0 : 168.0;
    final rot = up ? (side < 0 ? 35.0 : -35.0) : (side < 0 ? -20.0 : 20.0);
    return _e(x, y, 15, 24, _Paint.body, rotate: rot);
  }

  return [
    ..._bodyEars(a),
    arm(-1, false),
    arm(1, pose == Pose.wave),
    _e(66, 214, 24, 12, _Paint.foot),
    _e(134, 214, 24, 12, _Paint.foot),
    _e(100, 132, 86, 84, _Paint.body),
    _e(100, 178, 44, 30, _Paint.belly, opacity: .75),
    _e(68, 88, 24, 13, _Paint.white, rotate: -25, opacity: .38),
    if (a == Animal.owl) _p('M88 132 L100 146 L112 132 Z', _Paint.beak),
    if (a == Animal.fox) _e(100, 150, 34, 24, _Paint.belly),
    if (pose == Pose.sleep)
      for (final x in eyeX) _p('M${x - 12} $eyeY Q$x ${eyeY + 10} ${x + 12} $eyeY', _Paint.ink, stroke: true)
    else
      for (final x in eyeX) ...[_e(x, eyeY, 11, 14, _Paint.ink), _c(x + 4, eyeY - 6, 4.5, _Paint.white)],
    _e(54, 150, 14, 9, _Paint.blush, opacity: .85),
    _e(146, 150, 14, 9, _Paint.blush, opacity: .85),
    if (pose == Pose.sleep)
      _e(100, 152, 7, 5, _Paint.ink)
    else ...[
      _p('M86 143 Q100 146 114 143 Q113 164 100 164 Q87 164 86 143 Z', _Paint.ink),
      _e(100, 157, 8, 5, _Paint.tongue),
    ],
  ];
}

/// The lion that guides the grown-up setup screens (preview v6).
const _lion = _AnimalColors(Color(0xFFFFE88A), LioraTokens.sun400, LioraTokens.sun600, LioraTokens.sun400, Color(0xFFE0A800));
const _lionNose = Color(0xFFC98800);

List<_Piece> _lionBody(bool wave) => [
      for (var i = 0; i < 12; i++) _c(100 + 70 * cos(i * pi / 6), 112 + 66 * sin(i * pi / 6), 30, _Paint.mane),
      if (wave) _e(176, 92, 16, 24, _Paint.body, rotate: -30),
      _e(66, 214, 22, 11, _Paint.foot),
      _e(134, 214, 22, 11, _Paint.foot),
      _e(100, 180, 52, 40, _Paint.body),
      _c(100, 112, 62, _Paint.body),
      _c(52, 62, 14, _Paint.body),
      _c(148, 62, 14, _Paint.body),
      _e(76, 76, 18, 10, _Paint.white, rotate: -25, opacity: .45),
      for (final x in [76.0, 124.0]) ...[_e(x, 104, 10, 13, _Paint.ink), _c(x + 4, 98, 4.5, _Paint.white)],
      _e(100, 124, 12, 8, _Paint.beak),
      _e(62, 128, 12, 8, _Paint.blush, opacity: .8),
      _e(138, 128, 12, 8, _Paint.blush, opacity: .8),
      if (wave)
        _p('M88 134 Q100 137 112 134 Q111 151 100 151 Q89 151 88 134 Z', _Paint.ink)
      else
        _p('M86 150 Q100 138 114 150', _Paint.ink, stroke: true),
    ];

class _AnimalPainter extends CustomPainter {
  _AnimalPainter(this.colors, this.pieces, this.viewBox, {this.beak = LioraTokens.sun600});
  final _AnimalColors colors;
  final List<_Piece> pieces;
  final Size viewBox;
  final Color beak;

  static final _cache = <String, Path>{};

  Color _color(_Paint p) {
    final c = colors;
    return switch (p) {
      _Paint.body => c.base,
      _Paint.ear => c.ear,
      _Paint.belly => c.belly,
      _Paint.foot => c.foot,
      _Paint.ink => LioraTokens.ink,
      _Paint.white => LioraTokens.surface,
      _Paint.blush => LioraTokens.peach400,
      _Paint.tongue => _tongue,
      _Paint.beak => beak,
      _Paint.mane => c.ear,
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = min(size.width / viewBox.width, size.height / viewBox.height);
    canvas.save();
    canvas.translate((size.width - viewBox.width * s) / 2, (size.height - viewBox.height * s) / 2);
    canvas.scale(s);
    final c = colors;
    final bodyShader = RadialGradient(
      center: const Alignment(-0.24, -0.36),
      radius: 0.75,
      colors: [c.light, c.base],
    ).createShader(Offset.zero & viewBox);
    for (final piece in pieces) {
      final paint = Paint()..color = _color(piece.paint).withValues(alpha: piece.opacity);
      if (piece.paint == _Paint.body) paint.shader = bodyShader;
      if (piece.stroke) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = LioraTokens.brush / s // one brush at the drawn size
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      }
      switch (piece.shape) {
        case _Ellipse(:final cx, :final cy, :final rx, :final ry, :final rotate):
          canvas.save();
          canvas.translate(cx, cy);
          if (rotate != 0) canvas.rotate(rotate * pi / 180);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2), paint);
          canvas.restore();
        case _PathShape(:final d):
          canvas.drawPath(_cache.putIfAbsent(d, () => svgPath(d)), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AnimalPainter old) => old.colors != colors || !identical(old.pieces, pieces);
}

/// The small round head used on tiles, chips and rows.
class AnimalHead extends StatelessWidget {
  const AnimalHead(this.animal, {super.key});
  final Animal animal;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(painter: _AnimalPainter(_colors[animal]!, _mini(animal), const Size(100, 100)), size: Size.infinite),
      );
}

/// The child's whole character (home, Add child).
class AnimalCharacter extends StatelessWidget {
  const AnimalCharacter(this.animal, {super.key, this.pose = Pose.idle});
  final Animal animal;
  final Pose pose;

  static const aspect = 200 / 230;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
            painter: _AnimalPainter(_colors[animal]!, _body(animal, pose), const Size(200, 230)),
            size: Size.infinite),
      );
}

/// The lion on the setup screens: waving, or sad on the offline state.
class Lion extends StatelessWidget {
  const Lion({super.key, this.sad = false});
  final bool sad;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
            painter: _AnimalPainter(_lion, _lionBody(!sad), const Size(200, 230), beak: _lionNose),
            size: Size.infinite),
      );
}
