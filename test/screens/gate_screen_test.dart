import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Screen 9 · Gate, the board's choice (preview v6 notes "gate"; spec v6 §9;
/// ADR-003 rev 2 §3; LIO-62 §4). Step 1: hold the 40 pt ⚙ for 2 s (a tap or
/// a shorter hold does nothing; no sound). Step 2: type the number written in
/// words in the parent-area language. A wrong answer gives a new number. No
/// lockout, no counter, no timer. The house button goes back to play.
/// It replaces the LIO-7 gate and its visible parent button.
void main() {
  Map<String, dynamic> oneChild({String parent = 'en', String play = 'en', AgeBand band = AgeBand.early}) =>
      v2Doc([Kid('solo', 'cat', birthdayFor(band), nickname: 'Solo', playLanguage: play)],
          parentLanguage: parent);

  final gateOpen = find.byKey(const Key('gate-key-0'));
  final icon = find.byKey(const Key('parent-icon'));

  group('step 1: hold the ⚙ for 2 s', () {
    testWidgets('a tap and holds of 0.5, 1.0, 1.5 and 1.9 s do nothing', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      await tester.tap(icon);
      await settle(tester);
      expect(gateOpen, findsNothing);
      for (final ms in [500, 1000, 1500, 1900]) {
        await hold(tester, icon, Duration(milliseconds: ms));
        await settle(tester, 10);
        expect(gateOpen, findsNothing, reason: '$ms ms hold');
        expect(find.byKey(const Key('home-start-card')), findsOneWidget);
      }
      await unmount(tester);
    });

    testWidgets('two short holds do not add up to 2 s', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      await hold(tester, icon, const Duration(milliseconds: 1200));
      await hold(tester, icon, const Duration(milliseconds: 1200));
      await settle(tester, 10);
      expect(gateOpen, findsNothing);
      await unmount(tester);
    });

    testWidgets('a 2 s hold opens the gate, silently (no clip while holding)', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      final before = s.clips.played.length;
      final g = await tester.startGesture(tester.getCenter(icon));
      for (var i = 0; i < 19; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(s.clips.played.length, before, reason: 'no sound while holding');
      expect(gateOpen, findsNothing, reason: '1.9 s: not yet');
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await g.up();
      await settle(tester);
      expect(gateOpen, findsOneWidget);
      await quiet(tester, s.clips);
      await unmount(tester);
    });

    for (final e in v6Screens.entries) {
      testWidgets('${e.key}: the ⚙ is the only way in: the old LIO-7 corner gate and its '
          'visible parent button are gone', (tester) async {
        final s = await pumpShell(tester, doc: oneChild(), size: e.value);
        await quiet(tester, s.clips);
        expect(icon, findsOneWidget);
        expect(find.byKey(const Key('home-start-card')), findsOneWidget);
        expect(find.byKey(const Key('parent-hotspot')), findsNothing);
        expect(find.byKey(const Key('reset-progress')), findsNothing);
        // The ⚙ sits in the top-right corner (preview v6 `parentIcon`: phone
        // top 58 / right 22, tablet top 20 / right 20), so the probe below can
        // only land where the old hotspot was, never on the ⚙.
        const corner = Offset(6, 6);
        final iconRect = tester.getRect(icon);
        expect(iconRect.left, greaterThan(e.value.width / 2), reason: '⚙ on the right');
        expect(iconRect.top, lessThan(e.value.height / 4), reason: '⚙ at the top');
        expect(iconRect.inflate(minGap).contains(corner), isFalse);
        // A 3 s hold on the top-left corner (where the old hotspot was) opens nothing.
        final g = await tester.startGesture(corner);
        await tester.pump(const Duration(seconds: 3));
        await g.up();
        await settle(tester);
        expect(gateOpen, findsNothing);
        expect(find.byKey(const Key('reset-progress')), findsNothing);
        await unmount(tester);
      });
    }
  });

  group('step 2: a number written in words', () {
    for (final parent in v6Languages) {
      testWidgets('parent language $parent: one number in words, two slots, keys 0–9 and '
          'delete, no OK key', (tester) async {
        final s = await pumpShell(tester, doc: oneChild(parent: parent));
        await quiet(tester, s.clips);
        await hold(tester, icon, const Duration(milliseconds: 2300));
        await quiet(tester, s.clips);
        final n = gateNumberOnScreen(tester, parent);
        expect(n, inInclusiveRange(21, 99));
        expect(keysWithPrefix('gate-slot-').toSet(), {'gate-slot-0', 'gate-slot-1'});
        expect(keysWithPrefix('gate-key-').toSet(),
            {for (var d = 0; d <= 9; d++) 'gate-key-$d', 'gate-key-delete'});
        final digits = RegExp('(?<![0-9])$n(?![0-9])');
        expect(allTexts(tester).any(digits.hasMatch), isFalse,
            reason: 'the number is never shown in digits');
        expect(anyTextEquals(tester, v6Strings(parent)['gate.prompt']!), isTrue);
        await unmount(tester);
      });
    }

    testWidgets('the right number opens the parent area (Profiles)', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await openParentArea(tester, s);
      await unmount(tester);
    });

    testWidgets('delete removes the last digit', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      await hold(tester, icon, const Duration(milliseconds: 2300));
      await quiet(tester, s.clips);
      final n = gateNumberOnScreen(tester, 'en');
      final wrongFirst = (n ~/ 10) == 9 ? 2 : (n ~/ 10) + 1;
      await tester.tap(find.byKey(Key('gate-key-$wrongFirst')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('gate-key-delete')));
      await settle(tester);
      expect(gateNumberOnScreen(tester, 'en'), n, reason: 'one digit typed: still the same number');
      await typeOnGate(tester, n);
      expect(find.byKey(const Key('pa-tab-profiles')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('a wrong answer gives a new number and the gentle line; no lockout '
        'after 30 wrong answers', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      await hold(tester, icon, const Duration(milliseconds: 2300));
      await quiet(tester, s.clips);
      for (var i = 0; i < 30; i++) {
        final n = gateNumberOnScreen(tester, 'en');
        await typeOnGate(tester, n == 21 ? 22 : 21);
        expect(find.byKey(const Key('pa-tab-profiles')), findsNothing);
        expect(gateNumberOnScreen(tester, 'en'), isNot(n), reason: 'a new number');
        expect(anyTextEquals(tester, v6Strings('en')['gate.wrong']!), isTrue);
        expect(gateOpen, findsOneWidget, reason: 'keys still there: no lockout');
      }
      await typeOnGate(tester, gateNumberOnScreen(tester, 'en'));
      expect(find.byKey(const Key('pa-tab-profiles')), findsOneWidget,
          reason: 'the right answer still opens at once');
      await unmount(tester);
    });

    testWidgets('no timer: 10 minutes on the gate change nothing, then it still opens',
        (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      await hold(tester, icon, const Duration(milliseconds: 2300));
      await quiet(tester, s.clips);
      final n = gateNumberOnScreen(tester, 'en');
      for (var i = 0; i < 10; i++) {
        s.clock.advance(const Duration(minutes: 1));
        await tester.pump(const Duration(minutes: 1));
      }
      expect(gateNumberOnScreen(tester, 'en'), n);
      expect(gateOpen, findsOneWidget);
      await typeOnGate(tester, n);
      expect(find.byKey(const Key('pa-tab-profiles')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('nothing about the gate is saved (no counter)', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      final before = List.of(s.files.files[progressFile]!);
      await hold(tester, icon, const Duration(milliseconds: 2300));
      await quiet(tester, s.clips);
      for (var i = 0; i < 3; i++) {
        final n = gateNumberOnScreen(tester, 'en');
        await typeOnGate(tester, n == 21 ? 22 : 21);
      }
      expect(s.files.files[progressFile], before);
      await unmount(tester);
    });
  });

  group('the house button and the child who lands here', () {
    for (final play in v6Languages) {
      testWidgets('opening says the grown-ups caption in the child\'s language ($play)',
          (tester) async {
        final s = await pumpShell(tester, doc: oneChild(play: play, parent: 'en'));
        await quiet(tester, s.clips);
        final before = s.clips.played.length;
        await hold(tester, icon, const Duration(milliseconds: 2300));
        final after = s.clips.played.skip(before).toList();
        expect(after.map((c) => c.id), contains('gate.caption'));
        expect(after.firstWhere((c) => c.id == 'gate.caption').lang, play);
        await quiet(tester, s.clips);
        await unmount(tester);
      });
    }

    testWidgets('from the home, the house goes back to that home', (tester) async {
      final s = await pumpShell(tester, doc: oneChild());
      await quiet(tester, s.clips);
      await hold(tester, icon, const Duration(milliseconds: 2300));
      await quiet(tester, s.clips);
      await tester.tap(find.byKey(const Key('gate-house')));
      await settle(tester);
      expect(s.clips.ids, contains('home.back'));
      await quiet(tester, s.clips);
      expect(gateOpen, findsNothing);
      expect(find.byKey(const Key('home-start-card')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('from the picker, the house goes back to the picker', (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(3)));
      await quiet(tester, s.clips);
      await hold(tester, icon, const Duration(milliseconds: 2300));
      await quiet(tester, s.clips);
      await tester.tap(find.byKey(const Key('gate-house')));
      await settle(tester);
      await quiet(tester, s.clips);
      expect(keysWithPrefix('picker-child-'), hasLength(3));
      await unmount(tester);
    });

    for (final e in v6Screens.entries) {
      for (final band in AgeBand.values) {
        for (final parent in v6Languages) {
          testWidgets('${e.key}, $band, $parent: house = max(72, band); keys 84 × 64; '
              'every target at least 48', (tester) async {
            final s = await pumpShell(tester, size: e.value, doc: oneChild(band: band, parent: parent));
            await quiet(tester, s.clips);
            await hold(tester, icon, const Duration(milliseconds: 2300));
            await quiet(tester, s.clips);
            final house = rectOf(tester, 'gate-house');
            final want = bandMin(band) > roundChildButtonFloor ? bandMin(band) : roundChildButtonFloor;
            expect(shortSide(house), moreOrLessEquals(want, epsilon: 0.5));
            for (var d = 0; d <= 9; d++) {
              final k = rectOf(tester, 'gate-key-$d');
              expect(k.width, greaterThanOrEqualTo(84 - 0.5), reason: 'key $d width');
              expect(k.height, greaterThanOrEqualTo(64 - 0.5), reason: 'key $d height');
            }
            expectGrownUpTargets(tester, where: 'gate');
            await unmount(tester);
          });
        }
      }
    }

    testWidgets('opened from the picker, the house uses the youngest child\'s band',
        (tester) async {
      final s = await pumpShell(tester,
          doc: v2Doc([
            Kid('a', 'cat', earlyBirthday),
            Kid('b', 'bear', toddlerBirthday),
          ]));
      await quiet(tester, s.clips);
      await hold(tester, icon, const Duration(milliseconds: 2300));
      await quiet(tester, s.clips);
      expect(shortSide(rectOf(tester, 'gate-house')), moreOrLessEquals(tapToddler, epsilon: 0.5));
      await unmount(tester);
    });
  });
}
