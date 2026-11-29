import 'dart:math';

import 'package:flutter/painting.dart';

/// Places shapes so they never overlap and stay inside the safe area
/// (ADR-001 §6). Non-overlap holds by construction: the safe area is cut
/// into a grid, each shape gets its own cell, with random jitter inside it.
class PlacementEngine {
  const PlacementEngine();

  static const double minShape = 72;
  static const double phoneCap = 220;
  static const double tabletCap = 300;

  /// A screen whose shortest side is at least this is a tablet.
  static const double tabletShortestSide = 600;

  /// System insets, then a margin of max(24 dp, 6% of the shortest side).
  static Rect safeArea(Size canvas, EdgeInsets insets) {
    final r = insets.deflateRect(Offset.zero & canvas);
    return r.deflate(max(24.0, 0.06 * r.shortestSide));
  }

  /// Largest shape side for this screen.
  static double capFor(Size canvas) =>
      canvas.shortestSide >= tabletShortestSide ? tabletCap : phoneCap;

  List<Rect> place(Size canvas, EdgeInsets insets, int count, Random rng, {Rect? region}) {
    if (count <= 0) return const [];
    var area = safeArea(canvas, insets);
    if (region != null) area = area.intersect(region);

    // The grid with at least [count] cells whose smaller cell side is largest.
    var cols = 1, rows = count;
    var best = -1.0;
    for (var c = 1; c <= count; c++) {
      final r = (count / c).ceil();
      final side = min(area.width / c, area.height / r);
      if (side > best + 1e-9) {
        best = side;
        cols = c;
        rows = r;
      }
    }
    final cellW = area.width / cols, cellH = area.height / rows;
    final cellMin = min(cellW, cellH);
    final size = min(cellMin, (cellMin * 0.8).clamp(minShape, capFor(canvas)));

    final cells = [for (var i = 0; i < cols * rows; i++) i]..shuffle(rng);
    return [
      for (final cell in cells.take(count))
        Rect.fromLTWH(
          area.left + (cell % cols) * cellW + rng.nextDouble() * (cellW - size),
          area.top + (cell ~/ cols) * cellH + rng.nextDouble() * (cellH - size),
          size,
          size,
        ),
    ];
  }
}
