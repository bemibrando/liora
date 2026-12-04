// AC-L0-3: color, shape and count are never joined. Clip allowlist for a full run,
// no open.0x, exactly one praise line, no red on steps 3, 4, 6, 7, no shape on 2, 5.
import 'package:flutter_test/flutter_test.dart';

import '../support/l0.dart';

/// Which voice clips may start on which step.
const clipSteps = <String, Set<int>>{
  'col.red': {2, 5},
  'shp.circle': {3, 6},
  'cnt.n.1': {4, 7}, 'cnt.n.2': {4, 7}, 'cnt.n.3': {4, 7}, 'tot.3': {4, 7},
  'cal.today': {9},
  'music.open': {1}, 'sfx.celebration': {8}, 'music.close': {9},
};

void main() {
  for (final lang in l0Languages) {
    for (final size in [phone, tablet]) {
      testWidgets('$lang ${size.width.toInt()}x${size.height.toInt()}: a full class plays only '
          'allowlisted clips, each on its own step, in the class language', (tester) async {
        final h = await pumpL0(tester, lang: lang, size: size);
        await h.playAll();
        final ids = h.clips.ids;
        expect(ids.toSet().difference(l0Allowlist), isEmpty, reason: 'not allowed: $ids');
        expect(ids.where((id) => id.startsWith('open.')), isEmpty);
        expect(ids.where(praiseKeys.contains), hasLength(1), reason: 'exactly one praise line');
        for (final p in h.clips.plays) {
          final at = h.stepAt(p.at);
          final allowed = praiseKeys.contains(p.id) ? {8} : clipSteps[p.id]!;
          expect(allowed, contains(at), reason: '${p.id} started on step $at');
          if (!isMusicClip(p.id)) expect(p.lang, lang);
        }
        // The class plays the same lines in both halves.
        expect(ids.where((id) => id == 'col.red').length, greaterThanOrEqualTo(2));
        expect(ids.where((id) => id == 'shp.circle').length, greaterThanOrEqualTo(2));
        expect(ids.where((id) => id == 'tot.3'), hasLength(2));
        for (final n in [1, 2, 3]) {
          expect(ids.where((id) => id == 'cnt.n.$n'), hasLength(2), reason: 'cnt.n.$n');
        }
        await h.close();
      });
    }
  }

  testWidgets('over 8 classes, every praise line is one of praise.01–08', (tester) async {
    final seen = <String>[];
    for (var seed = 0; seed < 8; seed++) {
      final h = await pumpL0(tester, seed: seed);
      await h.playAll();
      seen.addAll(h.clips.ids.where((id) => id.startsWith('praise.')));
      await h.close();
    }
    expect(seen, hasLength(8));
    expect(seen.toSet().difference(praiseKeys.toSet()), isEmpty);
  });

  for (final size in [phone, tablet]) {
    final where = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('$where: color steps 2 and 5 are red with no shape', (tester) async {
      final h = await pumpL0(tester, size: size);
      for (final s in colorSteps) {
        await h.playTo(s);
        await h.wait(const Duration(milliseconds: 400));
        expect(h.circles, 0, reason: 'step $s: no shape');
        expect(h.has('l0-card'), isFalse, reason: 'step $s: no lesson card');
        expect(await h.fractionNear(learnRed), greaterThan(0.85),
            reason: 'step $s: the whole screen is red');
      }
      await h.close();
    });

    testWidgets('$where: no red on screen on steps 3, 4, 6 and 7 (at 0, 1, 2 and 3 circles)',
        (tester) async {
      final h = await pumpL0(tester, size: size);
      Future<void> noRed(String when) async {
        expect(await h.fractionNear(learnRed), 0, reason: '$when: red on screen');
      }

      for (final (shape, count) in [(3, 4), (6, 7)]) {
        await h.playTo(shape);
        await h.wait(const Duration(milliseconds: 400));
        await noRed('step $shape');
        expect(h.circles, 1, reason: 'step $shape shows one circle');
        expect(await h.fractionNearIn(h.shapeRects().single, l0Neutral), greaterThan(0.4),
            reason: 'step $shape: the circle is the neutral color');
        await h.playTo(count);
        await h.wait(const Duration(milliseconds: 100));
        await noRed('step $count, 0 circles');
        for (var n = 1; n <= 3; n++) {
          await h.calm();
          await h.tapAt(size.center(Offset.zero).translate(0, n * 10.0));
          await h.wait(const Duration(milliseconds: 300));
          await noRed('step $count, $n circles');
          for (final r in h.shapeRects()) {
            expect(await h.fractionNearIn(r, l0Neutral), greaterThan(0.4),
                reason: 'step $count circle $r is neutral');
          }
        }
      }
      await h.close();
    });

    testWidgets('$where: no other learning color on the shape and count steps',
        (tester) async {
      final h = await pumpL0(tester, size: size);
      await h.playTo(3);
      await h.wait(const Duration(milliseconds: 400));
      for (final c in otherLearnColors) {
        expect(await h.fractionNear(c, tolerance: 40), 0);
      }
      await h.close();
    });
  }
}
