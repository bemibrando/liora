// AC-L0-5: help on the tap-to-advance steps 2, 3, 5, 6 (and the count halo on 4, 7).
// About 8 s, or 10–12 s for ages 1.5–3, counted from the end of the step's line.
// The line plays once more, the right edge glows, and the step never moves on.
import 'package:flutter_test/flutter_test.dart';

import '../support/l0.dart';

const stepClip = {2: 'col.red', 3: 'shp.circle', 5: 'col.red', 6: 'shp.circle'};

void main() {
  for (final band in AgeBand.values) {
    final toddler = band == AgeBand.toddler;
    final lo = toddler ? helpToddlerMin : helpMin, hi = toddler ? helpToddlerMax : helpMax;

    for (final s in tapSteps) {
      testWidgets('$band, step $s: help after ${lo.inSeconds}–${hi.inSeconds} s: the line once '
          'more and a right-edge glow; the step never moves on', (tester) async {
        final h = await pumpL0(tester, band: band);
        await h.playTo(s);
        final clip = stepClip[s]!;
        final first = h.clips.plays.lastWhere((p) => p.id == clip);
        await h.waitUntil(() => first.endedAt != null, what: 'the step line to end');
        final end = first.endedAt!;
        final count = h.clips.plays.length;

        await h.wait(lo - (h.elapsed - end) - const Duration(milliseconds: 100));
        expect(h.clips.plays.length, count, reason: 'no help before ${lo.inSeconds} s');
        expect(h.has('l0-help-glow'), isFalse);

        await h.waitUntil(() => h.clips.plays.length > count,
            timeout: hi - (h.elapsed - end) + const Duration(milliseconds: 100),
            what: 'the help line');
        expect(h.clips.plays.skip(count).map((p) => p.id), [clip],
            reason: "the step's own line, nothing else");
        await h.wait(const Duration(milliseconds: 300));
        expect(h.has('l0-help-glow'), isTrue);

        await h.wait(const Duration(seconds: 60));
        expect(h.step, s, reason: 'help never moves the class on');
        expect(h.clips.plays.length, count + 1, reason: 'the line plays once more, only once');
        expect(h.has('l0-help-glow'), isTrue, reason: 'the glow stays until a touch');
        await h.close();
      });
    }

    for (final s in countSteps) {
      testWidgets('$band, step $s: on a clear count screen, the next spot gets a sun halo after '
          '${lo.inSeconds}–${hi.inSeconds} s; nothing is added and the step stays',
          (tester) async {
        final h = await pumpL0(tester, band: band);
        await h.playTo(s);
        final start = h.elapsed;
        await h.wait(lo - const Duration(milliseconds: 100));
        expect(h.has('l0-help-halo'), isFalse);
        await h.waitUntil(() => h.has('l0-help-halo'),
            timeout: hi - (h.elapsed - start) + const Duration(milliseconds: 100),
            what: 'the halo');
        await h.wait(const Duration(seconds: 60));
        expect((h.step, h.circles), (s, 0));
        expect(h.clips.plays.where((p) => p.id.startsWith('cnt.') || p.id == 'tot.3'), isEmpty);
        expect(h.has('l0-help-glow'), isFalse, reason: 'side taps are off: no edge glow');
        await h.close();
      });
    }
  }

  for (final s in [2, 5]) {
    testWidgets('step $s: a touch anywhere ends the glow', (tester) async {
      final h = await pumpL0(tester);
      await h.playTo(s);
      await h.waitUntil(() => h.has('l0-help-glow'), timeout: const Duration(seconds: 15));
      await h.tapLeft(); // does nothing on this step, but it is a touch
      await h.wait(const Duration(milliseconds: 500));
      expect(h.step, s);
      expect(h.has('l0-help-glow'), isFalse);
      await h.close();
    });
  }

  testWidgets('going back and forward again starts a fresh help timer', (tester) async {
    final h = await pumpL0(tester);
    await h.playTo(3);
    await h.calm();
    await h.wait(const Duration(seconds: 6));
    await h.tapLeft();
    await h.waitStep(2);
    await h.calm();
    await h.tapRight();
    await h.waitStep(3);
    final line = h.clips.plays.lastWhere((p) => p.id == 'shp.circle');
    await h.waitUntil(() => line.endedAt != null);
    final count = h.clips.plays.length;
    await h.wait(helpToddlerMin - (h.elapsed - line.endedAt!) - const Duration(milliseconds: 100));
    expect(h.clips.plays.length, count, reason: 'the timer started again on the new visit');
    expect(h.has('l0-help-glow'), isFalse);
    await h.close();
  });

  testWidgets('no idle help on steps 1, 8 and 9: step 9 waits with no repeat and no glow',
      (tester) async {
    final h = await pumpL0(tester);
    for (var i = 0; i < 60 && h.step == 1; i++) {
      await h.wait(const Duration(milliseconds: 100));
      expect(h.has('l0-help-glow'), isFalse);
    }
    await h.playTo(8);
    while (h.step == 8) {
      await h.wait(const Duration(milliseconds: 100));
      expect(h.has('l0-help-glow'), isFalse);
    }
    expect(h.step, 9);
    await h.wait(const Duration(seconds: 60));
    expect(h.step, 9);
    expect(h.clips.ids.where((id) => id == 'cal.today'), hasLength(1));
    expect(h.has('l0-help-glow'), isFalse);
    expect(h.has('l0-sticker'), isFalse);
    expect(h.home, isFalse, reason: 'the calendar waits for today, with no time limit');
    await h.close();
  });
}
