// AC-L0-9: a class at normal pace takes at most 2 minutes. Clip lengths are Ari's
// placeholders (LIO-54); re-run with the recorded lengths when they arrive.
// Normal pace (Eli): the child reacts 1.0 s after each line ends; no help events.
import 'package:flutter_test/flutter_test.dart';

import '../support/l0.dart';

const reaction = Duration(seconds: 1);

Future<void> reactAfterVoice(L0Harness h) async {
  await h.wait(const Duration(milliseconds: 100));
  await h.waitUntil(() => !h.clips.voicePlaying, what: 'voice to end');
  await h.wait(reaction);
}

void main() {
  for (final lang in l0Languages) {
    testWidgets('$lang: a whole class at normal pace takes at most 2 minutes', (tester) async {
      final h = await pumpL0(tester, lang: lang, band: AgeBand.preschool);
      var helpSeen = false;
      while (!h.home) {
        final s = h.step;
        if (h.has('l0-help-glow') || h.has('l0-help-halo')) helpSeen = true;
        switch (s) {
          case 2 || 3 || 5 || 6:
            await reactAfterVoice(h);
            await h.tapRight();
            await h.waitUntil(() => h.step != s);
          case 4 || 7:
            await reactAfterVoice(h);
            if (h.step == s && h.circles < 3) {
              await h.tapAt(h.size.center(Offset.zero));
            }
          case 9:
            if (h.has('l0-sticker')) {
              await h.wait(const Duration(milliseconds: 100));
            } else {
              await reactAfterVoice(h);
              await h.tapToday();
            }
          default:
            await h.wait(const Duration(milliseconds: 100));
        }
        if (h.elapsed > const Duration(minutes: 5)) fail('class did not end (step ${h.step})');
      }
      final length = h.homeAt.single;
      // ignore: avoid_print
      print('AC-L0-9 $lang: class length ${(length.inMilliseconds / 1000).toStringAsFixed(1)} s '
          '(placeholder clips, 1.0 s reaction)');
      expect(helpSeen, isFalse, reason: 'normal pace has no help events');
      expect(length, lessThanOrEqualTo(classCeiling));
      await h.close();
    });
  }
}
