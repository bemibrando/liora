// AC-L0-2: side taps per step, the 0.6 s guard, drags and long presses ignored,
// back never re-enters a count, the celebration or the calendar, clips never overlap.
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l0.dart';

/// Moves the class may make on its own or by a tap: forward one step, or back
/// from a shape step to its color step.
bool allowedMove(int from, int to) =>
    to == from + 1 || (from == 3 && to == 2) || (from == 6 && to == 5);

void main() {
  testWidgets('step 1: the opening music moves on by itself after 2–3 s; side taps are off',
      (tester) async {
    final h = await pumpL0(tester);
    expect(h.step, 1);
    expect(h.clips.ids.first, 'music.open');
    await h.wait(const Duration(milliseconds: 700));
    await h.tapRight();
    await h.tapLeft();
    await h.wait(openingMin - h.elapsed - const Duration(milliseconds: 100));
    expect(h.step, 1, reason: 'not before 2 s, and side taps did not skip it');
    await h.waitStep(2, timeout: openingMax - h.elapsed + const Duration(milliseconds: 100));
    await h.close();
  });

  for (final (from, to) in [(2, 3), (3, 4), (5, 6), (6, 7)]) {
    testWidgets('step $from: a quick tap on the right half goes to step $to', (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(from);
      await h.calm();
      await h.tapRight();
      await h.waitStep(to, timeout: const Duration(seconds: 1));
      await h.close();
    });
  }

  for (final s in [2, 5]) {
    testWidgets('step $s: a left tap does nothing and says nothing', (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(s);
      await h.calm();
      final clipsBefore = h.clips.plays.length;
      await h.tapLeft();
      await h.wait(const Duration(seconds: 2));
      expect(h.step, s);
      expect(h.clips.plays.length, clipsBefore);
      await h.close();
    });
  }

  for (final (from, to) in [(3, 2), (6, 5)]) {
    testWidgets('step $from: a left tap goes back to step $to and only "Red!" plays again',
        (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(from);
      await h.calm();
      final before = h.clips.plays.length;
      await h.tapLeft();
      await h.waitStep(to, timeout: const Duration(seconds: 1));
      await h.calm();
      final newVoice = [for (final p in h.clips.plays.skip(before)) if (!isMusicClip(p.id)) p.id];
      expect(newVoice, ['col.red']);
      expect(h.has('l0-shape-0'), isFalse);
      await h.close();
    });
  }

  group('the 0.6 s guard', () {
    for (final s in tapSteps) {
      testWidgets('step $s: a right tap 0.5 s after the step starts is ignored; '
          'at 0.7 s it works', (tester) async {
        final h = await pumpL0(tester, manual: true);
        await h.playTo(s);
        expect(h.inStep, lessThan(const Duration(milliseconds: 200)));
        h.clips.finishVoice(); // the guard is about time, not about the voice
        await h.wait(const Duration(milliseconds: 500) - h.inStep);
        await h.tester.tapAt(h.rightPoint);
        await h.wait(const Duration(milliseconds: 150));
        expect(h.step, s, reason: 'tap at 0.5 s must be ignored');
        h.clips.finishVoice();
        await h.wait(const Duration(milliseconds: 700) - h.inStep);
        await h.tapRight();
        await h.waitStep(s + 1, timeout: const Duration(milliseconds: 500));
        await h.close();
      });
    }

    testWidgets('step 3: a left tap inside the guard does not go back', (tester) async {
      final h = await pumpL0(tester, manual: true);
      await h.playTo(3);
      h.clips.finishVoice();
      await h.wait(const Duration(milliseconds: 400) - h.inStep);
      await h.tester.tapAt(h.leftPoint);
      await h.wait(const Duration(milliseconds: 150));
      expect(h.step, 3);
      await h.close();
    });
  });

  group('drags and long presses are not side taps', () {
    for (final (s, right) in [(2, true), (3, false), (5, true), (6, false), (6, true)]) {
      final side = right ? 'right' : 'left';
      testWidgets('step $s, $side half: a 1 s press and a 100 pt drag change nothing',
          (tester) async {
        final h = await pumpL0(tester);
        await h.playTo(s);
        await h.calm();
        final p = right ? h.rightPoint : h.leftPoint;

        final g = await tester.startGesture(p);
        await h.wait(const Duration(seconds: 1));
        await g.up();
        await h.wait(const Duration(milliseconds: 300));
        expect(h.step, s, reason: 'long press');

        await tester.dragFrom(p, Offset(right ? -100 : 100, 0));
        await h.wait(const Duration(milliseconds: 300));
        expect(h.step, s, reason: 'horizontal drag');
        await tester.dragFrom(p, const Offset(0, 100));
        await h.wait(const Duration(milliseconds: 300));
        expect(h.step, s, reason: 'vertical drag');
        await h.close();
      });
    }
  });

  group('back never re-enters a count, the celebration or the calendar', () {
    for (final (s, end) in [(2, 2), (3, 2), (5, 5), (6, 5)]) {
      for (final gap in [const Duration(milliseconds: 100), const Duration(milliseconds: 700)]) {
        testWidgets('20 quick left taps on step $s, ${gap.inMilliseconds} ms apart, end on step $end',
            (tester) async {
          final h = await pumpL0(tester);
          await h.playTo(s);
          await h.calm();
          final from = h.visited.length - 1;
          for (var i = 0; i < 20; i++) {
            await tester.tapAt(h.leftPoint);
            await h.wait(gap);
          }
          await h.wait(const Duration(seconds: 1));
          final seen = h.visited.sublist(from);
          expect(seen.toSet().difference({2, 3, 5, 6}), isEmpty,
              reason: 'visited $seen: never 1, 4, 7, 8 or 9');
          if (s >= 5) expect(seen, everyElement(greaterThanOrEqualTo(5)), reason: '$seen');
          expect(h.step, end);
          expect(h.circles, 0);
          await h.close();
        });
      }
    }
  });

  group('side taps are off on steps 4, 7, 8 and 9', () {
    for (final s in countSteps) {
      testWidgets('step $s: a left tap is a count touch, not "back"', (tester) async {
        final h = await pumpL0(tester);
        await h.playTo(s);
        await h.calm();
        await h.tapLeft();
        await h.wait(const Duration(milliseconds: 300));
        expect(h.step, s);
        expect(h.circles, 1);
        await h.close();
      });
    }

    testWidgets('step 8: side taps neither go back nor skip the celebration', (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(8);
      for (var i = 0; i < 4; i++) {
        await h.wait(const Duration(milliseconds: 400));
        await tester.tapAt(i.isEven ? h.leftPoint : h.rightPoint);
      }
      expect(h.step, 8);
      await h.waitStep(9, timeout: celebrationMax);
      expect(h.inStep, lessThan(const Duration(milliseconds: 200)));
      await h.close();
    });

    testWidgets('step 9: side taps do nothing; only today places the sticker', (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(9);
      await h.calm();
      final today = tester.getRect(find.byKey(const Key('l0-today')));
      for (final p in [h.leftPoint, h.rightPoint, const Offset(30, 300), Offset(h.size.width - 30, h.size.height - 30)]) {
        if (today.inflate(4).contains(p)) continue;
        await h.tapAt(p);
      }
      await h.wait(const Duration(seconds: 3));
      expect(h.step, 9);
      expect(h.has('l0-sticker'), isFalse);
      expect(h.home, isFalse);
      await h.close();
    });
  });

  group('clips never overlap', () {
    for (final lang in l0Languages) {
      testWidgets('$lang: random taps at random moments, 5 whole classes: no two voice '
          'clips at once, and only allowed step moves', (tester) async {
        for (var seed = 0; seed < 5; seed++) {
          final h = await pumpL0(tester, lang: lang, seed: seed);
          final rnd = Random(seed);
          for (var i = 0; i < 600 && !h.home; i++) {
            final r = rnd.nextInt(10);
            if (r < 3) {
              await tester.tapAt(h.leftPoint);
            } else if (r < 6) {
              await tester.tapAt(h.rightPoint);
            } else if (r < 8) {
              await tester.tapAt(Offset(rnd.nextDouble() * h.size.width,
                  80 + rnd.nextDouble() * (h.size.height - 160)));
            } else if (h.has('l0-today')) {
              await tester.tap(find.byKey(const Key('l0-today')));
            }
            await h.wait(Duration(milliseconds: 50 + rnd.nextInt(1200)));
            expect(h.clips.overlapsAt, isEmpty, reason: 'seed $seed');
          }
          expect(h.home, isTrue, reason: 'seed $seed: class did not finish');
          for (var i = 1; i < h.visited.length; i++) {
            expect(allowedMove(h.visited[i - 1], h.visited[i]), isTrue,
                reason: 'seed $seed: ${h.visited}');
          }
          await h.close();
        }
      });
    }

    testWidgets('a right tap while "Red!" is still playing stops it before the next line',
        (tester) async {
      final h = await pumpL0(tester, manual: true);
      await h.playTo(2);
      await h.wait(const Duration(milliseconds: 800)); // "Red!" is still playing
      await h.tapRight();
      await h.wait(const Duration(seconds: 1));
      final red = h.clips.voicePlays.lastWhere((p) => p.id == 'col.red');
      if (h.step == 3) {
        expect(red.endedAt, isNotNull, reason: 'the old line was stopped');
      }
      expect(h.clips.overlapsAt, isEmpty);
      await h.close();
    });
  });
}
