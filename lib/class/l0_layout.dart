import 'dart:math';

import 'package:flutter/painting.dart';

import '../style/tokens.dart';

/// Sizes and places of the class on one screen, from preview v6 screen 7 and
/// `handoff-spec-v6` "Lesson 0 class look" (tablet 1024 × 768, phone 390 × 844).
class L0Layout {
  L0Layout(this.size) : tablet = size.shortestSide >= 600;

  final Size size;

  /// Tablet sizes from a 600 pt shortest side up; phone sizes below.
  final bool tablet;

  double _v(double onTablet, double onPhone) => tablet ? onTablet : onPhone;

  /// The white lesson card: tablet 24,64 976 × 612; phone 10,112 370 × 604
  /// (the same margins on other screen sizes).
  Rect get card => tablet
      ? Rect.fromLTRB(24, 64, size.width - 24, size.height - 92)
      : Rect.fromLTRB(10, 112, size.width - 10, size.height - 128);

  /// Count circles: 170 (tablet) / 130 (phone).
  double get countCircle => _v(170, 130);

  /// The circle on a shape step (preview: 330 / 260).
  double get shapeCircle => _v(330, 260);

  /// Edge arrows: 64 / 52, inset 16 / 8 from the edge.
  double get arrow => _v(64, 52);
  double get arrowInset => _v(16, 8);

  /// Width of the right-edge help glow.
  double get glowWidth => _v(80, 60);

  /// The spots of one count visit: [count] circles inside the card, at least
  /// a token gap from its edges and from each other. Same seed, same spots.
  List<Rect> countSpots(int seed, int count) {
    final d = countCircle, inner = card.deflate(LioraTokens.s3);
    final rng = Random(seed);
    final out = <Rect>[];
    for (var tries = 0; out.length < count && tries < 2000; tries++) {
      final r = Rect.fromLTWH(inner.left + rng.nextDouble() * (inner.width - d),
          inner.top + rng.nextDouble() * (inner.height - d), d, d);
      if (out.every((o) => !o.inflate(LioraTokens.s3 / 2).overlaps(r.inflate(LioraTokens.s3 / 2)))) out.add(r);
    }
    // Never stuck: a plain diagonal if random spots did not fit.
    if (out.length < count) {
      out.clear();
      for (var i = 0; i < count; i++) {
        final t = count == 1 ? 0.5 : i / (count - 1);
        out.add(Rect.fromLTWH(inner.left + t * (inner.width - d), inner.top + t * (inner.height - d), d, d));
      }
    }
    return out;
  }

  // --- calendar (a white sheet; day tiles 72 / 42) --------------------------
  double get dayTile => _v(72, 42);
  double get dayGap => _v(10, 6);
  double get sheetPad => _v(28, 12);
  double get sheetTop => _v(70, 110);
  double get dayNumberSize => _v(13, 10);
  double get calendarCharacter => _v(128, 92);

  /// The sheet for a month with [rows] week rows.
  Rect calendarSheet(int rows) {
    final w = 7 * dayTile + 6 * dayGap + 2 * sheetPad;
    final h = rows * dayTile + (rows - 1) * dayGap + 2 * sheetPad;
    final top = sheetTop + max(0.0, (size.height - sheetTop - h) / 2);
    return Rect.fromLTWH((size.width - w) / 2, top, w, h);
  }

  /// The tile of grid cell [i] (0 = first cell, Sunday of the first week).
  Rect dayRect(Rect sheet, int i) => Rect.fromLTWH(
      sheet.left + sheetPad + (i % 7) * (dayTile + dayGap),
      sheet.top + sheetPad + (i ~/ 7) * (dayTile + dayGap),
      dayTile,
      dayTile);

  /// Today's touch target: [target] square, centred on the tile, moved
  /// inwards only if it would leave the screen.
  Rect todayTarget(Rect tile, double target) {
    var r = Rect.fromCenter(center: tile.center, width: target, height: target);
    final dx = r.left < 0 ? -r.left : (r.right > size.width ? size.width - r.right : 0.0);
    final dy = r.top < 0 ? -r.top : (r.bottom > size.height ? size.height - r.bottom : 0.0);
    return r.shift(Offset(dx, dy));
  }
}
