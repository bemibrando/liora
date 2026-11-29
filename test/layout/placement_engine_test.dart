import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

void main() {
  const engine = PlacementEngine();

  for (final entry in testScreens.entries) {
    final (size, insets) = entry.value;
    final isTablet = size.shortestSide >= 600;
    final cap = isTablet ? 300.0 : 220.0;

    test('${entry.key}: 1..10 shapes, no overlap, inside safe area, '
        'size between 72 dp and ${cap.toInt()} dp', () {
      final safe = safeRect(size, insets);
      for (var count = 1; count <= 10; count++) {
        for (var seed = 0; seed < 100; seed++) {
          final rects = engine.place(size, insets, count, Random(seed));
          final why = 'count $count, seed $seed';
          expect(rects, hasLength(count), reason: why);
          expect(anyOverlap(rects), isFalse, reason: why);
          for (final r in rects) {
            expect(insideRect(r, safe), isTrue, reason: '$why: $r outside $safe');
            expect(r.width, inInclusiveRange(72.0, cap + 0.01), reason: why);
            expect(r.height, inInclusiveRange(72.0, cap + 0.01), reason: why);
          }
        }
      }
    });
  }

  test('same seed gives the same positions', () {
    const size = Size(360, 640);
    for (var seed = 0; seed < 20; seed++) {
      expect(engine.place(size, EdgeInsets.zero, 3, Random(seed)),
          engine.place(size, EdgeInsets.zero, 3, Random(seed)));
    }
  });

  test('different seeds give varied positions', () {
    const size = Size(800, 1280);
    final layouts = {
      for (var seed = 0; seed < 100; seed++)
        engine.place(size, EdgeInsets.zero, 3, Random(seed)).toString()
    };
    expect(layouts.length, greaterThanOrEqualTo(90));
  });
}
