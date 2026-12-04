// AC-L0-4: counting on steps 4 and 7.
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/l0.dart';

List<int> numbersSpoken(L0Harness h, int fromPlay) => [
      for (final p in h.clips.plays.skip(fromPlay))
        if (p.id.startsWith('cnt.n.')) int.parse(p.id.substring(6))
    ];

void main() {
  for (final s in countSteps) {
    testWidgets('step $s starts on a clear screen with 0 circles and no voice; the first '
        'touch, even on empty space, adds one circle and says "one"', (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(s);
      final before = h.clips.plays.length;
      await h.wait(const Duration(seconds: 2));
      expect(h.circles, 0);
      expect([for (final p in h.clips.plays.skip(before)) if (!isMusicClip(p.id)) p.id], isEmpty,
          reason: 'no line before the first touch (no open.0x)');
      await h.tapAt(Offset(30, h.size.height - 30)); // bottom-left corner, empty space
      await h.wait(const Duration(milliseconds: 100));
      expect(h.circles, 1);
      expect(numbersSpoken(h, before), [1]);
      await h.close();
    });
  }

  testWidgets('touches while a number is spoken are ignored: no circle, no line', (tester) async {
    final h = await pumpL0(tester, manual: true);
    await h.playTo(4);
    final before = h.clips.plays.length;
    await h.tapAt(h.size.center(Offset.zero));
    expect(h.circles, 1);
    expect(h.clips.voicePlaying, isTrue, reason: '"one" is still playing');
    for (var i = 0; i < 6; i++) {
      await h.tapAt(Offset(40.0 + 50 * i, h.size.height - 60));
    }
    expect(h.circles, 1);
    expect(numbersSpoken(h, before), [1]);
    h.clips.finishVoice();
    await h.wait(const Duration(milliseconds: 100));
    await h.tapAt(h.size.center(Offset.zero));
    expect(h.circles, 2);
    expect(numbersSpoken(h, before), [1, 2]);
    expect(h.clips.overlapsAt, isEmpty);
    await h.close();
  });

  for (final lang in l0Languages) {
    testWidgets('$lang: fast random tapping never skips or doubles a number; circles always '
        'equal the last number; no 4th circle', (tester) async {
      for (var seed = 0; seed < 10; seed++) {
        final h = await pumpL0(tester, lang: lang, seed: seed);
        final rnd = Random(seed);
        await h.playTo(4);
        for (final s in countSteps) {
          if (h.step != s) await h.playTo(s);
          final from = h.clips.plays.length;
          var most = 0;
          while (h.step == s) {
            await tester.tapAt(Offset(rnd.nextDouble() * h.size.width,
                100 + rnd.nextDouble() * (h.size.height - 200)));
            await h.wait(Duration(milliseconds: 20 + rnd.nextInt(300)),
                slice: const Duration(milliseconds: 20));
            if (h.step != s) break;
            final spoken = numbersSpoken(h, from);
            final totalStarted = h.clips.plays.skip(from).any((p) => p.id == 'tot.3');
            most = max(most, h.circles);
            if (!totalStarted && h.circles > 0) {
              expect(h.circles, spoken.last, reason: 'seed $seed step $s: circles = last number');
            }
            expect(spoken, [for (var i = 1; i <= spoken.length; i++) i],
                reason: 'seed $seed step $s: numbers in order, none skipped or doubled');
            expect(h.circles, lessThanOrEqualTo(3), reason: 'seed $seed: no 4th circle');
          }
          expect(numbersSpoken(h, from), [1, 2, 3]);
          expect(most, 3);
          expect(h.clips.plays.skip(from).where((p) => p.id == 'tot.3'), hasLength(1));
        }
        expect(h.clips.overlapsAt, isEmpty);
        await h.close();
      }
    });
  }

  for (final s in countSteps) {
    testWidgets('step $s: after the 3rd circle the total is said, the 3 circles stay about '
        '1.5 s, then the screen clears and the class goes on; later touches add nothing',
        (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(s);
      for (var i = 0; i < 3; i++) {
        await h.calm();
        await h.tapAt(Offset(60.0 + 100 * i, h.size.height - 200));
      }
      await h.waitUntil(() => h.clips.plays.any((p) => p.id == 'tot.3' && h.stepAt(p.at) == s),
          timeout: const Duration(seconds: 5), what: 'the total');
      final total = h.clips.plays.lastWhere((p) => p.id == 'tot.3');
      expect(h.clips.plays.last.id, 'tot.3', reason: 'the total follows "three"');
      expect(h.circles, 3);
      // Tap a lot during the total and the hold: never a 4th circle.
      while (h.elapsed - total.at < totalHoldAtLeast) {
        await tester.tapAt(Offset(h.size.width * 0.5, h.size.height * 0.4));
        await h.wait(const Duration(milliseconds: 100));
        expect(h.circles, 3, reason: 'all 3 circles stay, no 4th');
        expect(h.step, s);
      }
      await h.waitUntil(() => total.endedAt != null, what: 'the total to end');
      await h.waitStep(s + 1, timeout: const Duration(seconds: 3));
      expect(h.circles, 0);
      expect(h.clips.plays.where((p) => p.id.startsWith('cnt.') && h.stepAt(p.at) == s),
          hasLength(3));
      await h.close();
    });
  }

  for (final size in [phone, tablet]) {
    final where = '${size.width.toInt()}x${size.height.toInt()}';
    final circle = size == phone ? circlePhone : circleTablet;

    testWidgets('$where: 100 classes: step 7 is a new draw (not a copy of step 4), circles are '
        '${circle.toInt()} pt, inside the card and the screen, never overlapping',
        (tester) async {
      var identical = 0;
      for (var seed = 0; seed < 100; seed++) {
        final h = await pumpL0(tester, size: size, seed: seed, lengths: _fastClips);
        final layouts = <int, List<Rect>>{};
        for (final s in countSteps) {
          await h.playTo(s);
          expect(h.circles, 0, reason: 'seed $seed step $s starts with 0 circles');
          for (var i = 0; i < 3; i++) {
            await h.calm();
            await h.tapAt(Offset(size.width / 2, size.height - 40));
          }
          await h.wait(const Duration(milliseconds: 100));
          final rects = h.shapeRects();
          expect(rects, hasLength(3), reason: 'seed $seed step $s');
          final card = tester.getRect(find.byKey(const Key('l0-card')));
          final screen = Offset.zero & size;
          expect(anyOverlap(rects), isFalse, reason: 'seed $seed step $s: $rects');
          for (final r in rects) {
            expect(insideRect(r, screen, eps: 0.5), isTrue, reason: 'seed $seed: $r off screen');
            expect(insideRect(r, card, eps: 0.5), isTrue, reason: 'seed $seed: $r outside card');
            expect(shortSide(r), moreOrLessEquals(circle, epsilon: 1), reason: 'seed $seed: $r');
          }
          layouts[s] = rects;
        }
        if (_sameLayout(layouts[4]!, layouts[7]!)) identical++;
        await h.close();
      }
      expect(identical, lessThan(100), reason: 'step 7 copied step 4 in every run');
    });
  }
}

/// Short clips so 100 classes run quickly; the timing tests use Ari's lengths.
final _fastClips = {for (final k in l0Allowlist) k: 0.2};

bool _sameLayout(List<Rect> a, List<Rect> b) {
  Set<String> key(List<Rect> r) =>
      {for (final x in r) '${x.left.round()},${x.top.round()}'};
  return key(a).containsAll(key(b)) && key(b).containsAll(key(a));
}
