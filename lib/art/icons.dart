import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import 'svg_path.dart';

/// The preview's icon set (24 × 24 view box, one brush, round caps).
enum LioraIconName { home, speaker, gear, back, caret, check, people, chart, sliders, moon, play, del, info, plus, edit, arrow }

/// One mark of an icon: a path that is stroked with the brush, filled with
/// the icon colour, or filled/stroked with a fixed art colour.
class _Mark {
  const _Mark(this.d, {this.stroke = false, this.fill = false, this.fillColor, this.strokeColor});
  final String d;
  final bool stroke, fill;
  final Color? fillColor, strokeColor;
}

String _circle(double cx, double cy, double r) =>
    'M${cx - r} $cy A$r $r 0 1 0 ${cx + r} $cy A$r $r 0 1 0 ${cx - r} $cy Z';

final _icons = <LioraIconName, List<_Mark>>{
  LioraIconName.home: const [
    _Mark('M4 11.5 12 4l8 7.5', stroke: true),
    _Mark('M6.5 10v9.5h11V10', stroke: true),
    _Mark('M10.5 19.5v-5h3v5', stroke: true),
  ],
  LioraIconName.speaker: const [
    _Mark('M4 9.5h4l5-4v13l-5-4H4z', fill: true),
    _Mark('M16.5 8.5a5 5 0 0 1 0 7', stroke: true),
  ],
  LioraIconName.gear: [
    _Mark(_circle(12, 12, 3.5), stroke: true),
    const _Mark('M12 3v2.5M12 18.5V21M3 12h2.5M18.5 12H21M5.6 5.6l1.8 1.8M16.6 16.6l1.8 1.8M5.6 18.4l1.8-1.8M16.6 7.4l1.8-1.8',
        stroke: true),
  ],
  LioraIconName.back: const [_Mark('M14.5 5.5 8 12l6.5 6.5', stroke: true)],
  LioraIconName.caret: const [_Mark('M6.5 9.5 12 15l5.5-5.5', stroke: true)],
  LioraIconName.check: const [_Mark('M5.5 12.5l4 4 9-9', stroke: true)],
  LioraIconName.people: [
    _Mark(_circle(9, 8.5, 3.2), stroke: true),
    const _Mark('M3.5 19c.8-3.4 3-5 5.5-5s4.7 1.6 5.5 5', stroke: true),
    const _Mark('M16 5.5a3 3 0 0 1 0 6M17.5 14.5c1.6.6 2.6 2.1 3 4.5', stroke: true),
  ],
  LioraIconName.chart: const [_Mark('M5 19.5V13M12 19.5V5M19 19.5V10', stroke: true)],
  LioraIconName.sliders: [
    const _Mark('M5 7h14M5 17h14', stroke: true),
    _Mark(_circle(9, 7, 2.2), fill: true),
    _Mark(_circle(15, 17, 2.2), fill: true),
  ],
  LioraIconName.moon: const [
    _Mark('M19.5 14.5A8 8 0 1 1 9.5 4.5a6.2 6.2 0 0 0 10 10z',
        fillColor: LioraTokens.sun400, strokeColor: LioraTokens.purple700),
  ],
  LioraIconName.play: const [_Mark('M8.5 5.5 18.5 12l-10 6.5z', fill: true, stroke: true)],
  LioraIconName.del: const [
    _Mark('M9 6.5h11v11H9L4 12z', stroke: true),
    _Mark('M12 10l4 4M16 10l-4 4', stroke: true),
  ],
  LioraIconName.info: [
    _Mark(_circle(12, 12, 8), stroke: true),
    const _Mark('M12 11v5', stroke: true),
    _Mark(_circle(12, 7.8, 2), fill: true),
  ],
  LioraIconName.plus: const [_Mark('M12 5v14M5 12h14', stroke: true)],
  LioraIconName.edit: const [_Mark('M5 19l1-4.5L15.5 5l3.5 3.5L9.5 18z', stroke: true)],
  LioraIconName.arrow: const [_Mark('M5 12h14M13 6l6 6-6 6', stroke: true)],
};

final _paths = <String, Path>{};
Path _pathOf(String d) => _paths.putIfAbsent(d, () => svgPath(d));

/// A Liora icon. Strokes stay one brush wide at any size (the preview's
/// `vector-effect: non-scaling-stroke`). Decorative: it has no semantics;
/// the control around it carries the label.
class LioraIcon extends StatelessWidget {
  const LioraIcon(this.name, {super.key, required this.color, this.size = 24});
  final LioraIconName name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _IconPainter(name, color)),
        ),
      );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.name, this.color);
  final LioraIconName name;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    final m = Matrix4.diagonal3Values(scale, scale, 1).storage;
    for (final mark in _icons[name]!) {
      final p = _pathOf(mark.d).transform(m);
      final fill = mark.fillColor ?? (mark.fill ? color : null);
      if (fill != null) canvas.drawPath(p, Paint()..color = fill);
      final stroke = mark.strokeColor ?? (mark.stroke ? color : null);
      if (stroke != null) {
        canvas.drawPath(
            p,
            Paint()
              ..color = stroke
              ..style = PaintingStyle.stroke
              ..strokeWidth = LioraTokens.brush
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round);
      }
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.name != name || old.color != color;
}
