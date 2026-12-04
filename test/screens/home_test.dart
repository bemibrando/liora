import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Screen 6 · Child home and the 1-hour rest (preview v6 notes "home"; spec
/// v6 §6; ADR-003 rev 2 §4; LIO-62 §3). The card, the play button and the
/// animal all start the class. After a class, Start rests for 1 hour: nothing
/// starts, the animal sways and a calm line plays; the grown-ups' pill
/// "next class in N min" updates once a minute, never in seconds; the child
/// sees no countdown.
const startTargets = ['home-start-card', 'home-play', 'home-character'];

void main() {
  final en = v6Strings('en');

  Map<String, dynamic> oneChild(
          {List<DateTime> classes = const [],
          AgeBand band = AgeBand.early,
          String play = 'en',
          String parent = 'en'}) =>
      v2Doc([
        Kid('solo', 'cat', birthdayFor(band),
            nickname: 'Solo',
            playLanguage: play,
            events: [
              for (var i = 0; i < classes.length; i++)
                classCompleted('c${i.toString().padLeft(31, '0')}', classes[i]),
            ]),
      ], parentLanguage: parent);

  /// Moves the app clock and the test clock together, one second at a time.
  Future<void> wait(WidgetTester tester, FakeClock clock, Duration d) async {
    for (var s = 0; s < d.inSeconds; s++) {
      clock.advance(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }
  }

  String? pillText(WidgetTester tester) {
    final f = find.byKey(const Key('home-rest-pill'));
    if (f.evaluate().isEmpty) return null;
    return allTexts(tester, f).join(' ').trim();
  }

  group('ready', () {
    for (final play in v6Languages) {
      testWidgets('opening says the invite in the child\'s play language ($play)',
          (tester) async {
        final s = await pumpShell(tester, doc: oneChild(play: play));
        expect(s.clips.played.first.id, 'home.invite');
        expect(s.clips.played.first.lang, play);
        await quiet(tester, s.clips);
        await unmount(tester);
      });
    }

    for (final target in startTargets) {
      testWidgets('$target says "Start!" and opens the class (Lesson 0) for this child',
          (tester) async {
        final s = await pumpShell(tester, doc: oneChild());
        await quiet(tester, s.clips);
        await tester.tap(find.byKey(Key(target)));
        await settle(tester, 2);
        expect(s.clips.played.last.id, 'home.start');
        await quiet(tester, s.clips);
        expect(lessonFor('solo'), findsOneWidget);
        await unmount(tester);
      });
    }

    testWidgets('no rest pill and no text at all on the home (toddler band)', (tester) async {
      final s = await pumpShell(tester, doc: oneChild(band: AgeBand.toddler));
      await quiet(tester, s.clips);
      expect(find.byKey(const Key('home-start-card')), findsOneWidget);
      expect(find.byKey(const Key('home-rest-pill')), findsNothing);
      expect(textsOutside(tester, [find.byKey(const Key('parent-icon'))]), isEmpty);
      await unmount(tester);
    });
  });

  group('resting (1 hour after a class)', () {
    testWidgets('opening while resting plays nothing', (tester) async {
      final s = await pumpShell(tester,
          doc: oneChild(classes: [v6Now.subtract(const Duration(minutes: 2))]));
      await settle(tester, 10);
      expect(s.clips.played, isEmpty);
      expect(find.byKey(const Key('home-rest-pill')), findsOneWidget);
      await unmount(tester);
    });

    for (final target in startTargets) {
      testWidgets('$target while resting: nothing starts, the animal sways and the calm '
          'line plays', (tester) async {
        final s = await pumpShell(tester,
            doc: oneChild(classes: [v6Now.subtract(const Duration(minutes: 2))]));
        await settle(tester);
        final before = tester.getRect(find.byKey(const Key('home-character')));
        await tester.tap(find.byKey(Key(target)));
        var moved = false;
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (!sameRect(tester.getRect(find.byKey(const Key('home-character'))), before, eps: 0.5)) {
            moved = true;
          }
        }
        expect(moved, isTrue, reason: 'the animal sways');
        expect(s.clips.ids, contains('home.rest'));
        expect(s.clips.ids, isNot(contains('home.start')));
        await quiet(tester, s.clips);
        await settle(tester, 10);
        expect(anyLesson, findsNothing, reason: 'nothing starts');
        await unmount(tester);
      });
    }

    testWidgets('the grown-ups\' pill: whole minutes, once a minute, never seconds; '
        'the child sees no other text', (tester) async {
      final s = await pumpShell(tester,
          doc: oneChild(classes: [v6Now.subtract(const Duration(minutes: 2))]));
      await settle(tester);
      final pill = templatePattern(en['home.rest.pill']!, {});
      String minutesIn(String t) => RegExp(r'\d+').firstMatch(t)!.group(0)!;

      final first = pillText(tester)!;
      expect(pill.hasMatch(first), isTrue, reason: first);
      expect(first, fill(en['home.rest.pill']!, {'min': 58}));

      final seen = <String>[first];
      for (var sec = 0; sec < 150; sec++) {
        await wait(tester, s.clock, const Duration(seconds: 1));
        final t = pillText(tester)!;
        expect(pill.hasMatch(t), isTrue);
        expect(RegExp(r'\d+\s*(s|sec|seg|秒)\b').hasMatch(t), isFalse, reason: 'no seconds: $t');
        if (t != seen.last) seen.add(t);
        // Never anything with digits outside the pill (no countdown for the child).
        final others = textsOutside(tester, [find.byKey(const Key('home-rest-pill')),
          find.byKey(const Key('parent-icon'))]);
        expect(others, isEmpty, reason: 'child-facing text: $others');
      }
      expect([for (final t in seen) minutesIn(t)], ['58', '57', '56'],
          reason: 'changes once a minute: $seen');
      await unmount(tester);
    });

    testWidgets('the pill is in the parent-area language, not the child\'s', (tester) async {
      final ja = v6Strings('ja');
      final s = await pumpShell(tester,
          doc: oneChild(classes: [v6Now.subtract(const Duration(minutes: 2))],
              play: 'pt-BR', parent: 'ja'));
      await settle(tester);
      expect(pillText(tester), fill(ja['home.rest.pill']!, {'min': 58}));
      await quiet(tester, s.clips);
      await unmount(tester);
    });

    testWidgets('the rest ends by itself after 1 hour; then Start works', (tester) async {
      final s = await pumpShell(tester,
          doc: oneChild(classes: [v6Now.subtract(const Duration(minutes: 58, seconds: 30))]));
      await settle(tester);
      expect(find.byKey(const Key('home-rest-pill')), findsOneWidget);
      await wait(tester, s.clock, const Duration(seconds: 150));
      await settle(tester);
      expect(find.byKey(const Key('home-rest-pill')), findsNothing);
      await quiet(tester, s.clips);
      await tester.tap(find.byKey(const Key('home-play')));
      await settle(tester);
      await quiet(tester, s.clips);
      expect(lessonFor('solo'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('each child has its own rest', (tester) async {
      final s = await pumpShell(tester,
          doc: v2Doc([
            Kid('rested', 'cat', earlyBirthday,
                events: [classCompleted('r'.padLeft(32, '0'), v6Now.subtract(const Duration(minutes: 5)))]),
            Kid('fresh', 'bear', earlyBirthday),
          ]));
      await quiet(tester, s.clips);
      await tester.tap(find.byKey(const Key('picker-child-fresh')));
      await settle(tester);
      await quiet(tester, s.clips);
      expect(find.byKey(const Key('home-rest-pill')), findsNothing);
      await tester.tap(find.byKey(const Key('home-play')));
      await settle(tester);
      await quiet(tester, s.clips);
      expect(lessonFor('fresh'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('tap sizes by band (LIO-41), phone and tablet, three play languages', () {
    for (final e in v6Screens.entries) {
      for (final band in AgeBand.values) {
        for (final play in v6Languages) {
          for (final resting in [false, true]) {
            testWidgets('${e.key}, $band, $play${resting ? ', resting' : ''}', (tester) async {
              final s = await pumpShell(tester,
                  size: e.value,
                  doc: oneChild(
                      band: band,
                      play: play,
                      parent: play,
                      classes: resting ? [v6Now.subtract(const Duration(minutes: 2))] : []));
              await quiet(tester, s.clips);
              expectChildTargets(tester, band, sameAction: startTargets, where: 'home');
              final card = rectOf(tester, 'home-start-card');
              final play0 = rectOf(tester, 'home-play');
              final t = isTablet(e.value);
              expect(card.width, moreOrLessEquals(t ? 360 : 320, epsilon: 0.5), reason: 'card');
              expect(card.height, moreOrLessEquals(t ? 236 : 224, epsilon: 0.5), reason: 'card');
              expect(shortSide(play0), moreOrLessEquals(t ? 148 : 140, epsilon: 0.5),
                  reason: 'play button');
              expect(shortSide(play0), greaterThanOrEqualTo(bandMin(band)));
              await unmount(tester);
            });
          }
        }
      }
    }
  });
}
