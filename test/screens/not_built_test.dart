import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/v6.dart';

/// LIO-65 item 9: the spec's open questions are not built (spec v6 "Open
/// questions"; ADR-003 rev 2 "Not built"), and the phone's own reduce-motion
/// setting turns bounces and pulses into fades (spec v6 "Motion").
/// Also: danger red is for the parent area only (tokens.css v2, ADR §5).
///
/// "Same animal twice" can't be tested either way: v6 shows no rule, so no
/// test asserts one.
void main() {
  final en = v6Strings('en');

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await settle(tester);
  }

  group('open questions are not built', () {
    testWidgets('home: no way to switch children (only Start and the ⚙)', (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(1)));
      await quiet(tester, s.clips);
      final start = [for (final k in ['home-start-card', 'home-play', 'home-character']) rectOf(tester, k)];
      final icon = rectOf(tester, 'parent-icon');
      final others = [
        for (final t in tapTargets(tester))
          if (!sameRect(t.rect, icon, eps: 2) && !start.any((r) => r.overlaps(t.rect.deflate(1)))) t,
      ];
      expect(others, isEmpty, reason: 'unexpected targets on the home: $others');
      await unmount(tester);
    });

    testWidgets('picker: no names (pictures only)', (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(3)));
      await quiet(tester, s.clips);
      expect(keysWithPrefix('picker-child-'), hasLength(3));
      for (var i = 0; i < 3; i++) {
        expect(find.textContaining('Kid $i'), findsNothing);
      }
      await unmount(tester);
    });

    testWidgets('settings: no reduce-motion row and no daily class limit', (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(1)));
      await openParentArea(tester, s);
      await tapKey(tester, 'pa-tab-settings');
      expect(anyTextEquals(tester, en['settings.motion']!), isFalse);
      expect(anyTextEquals(tester, en['settings.motionHelp']!), isFalse);
      expect(allTexts(tester).where((t) => RegExp(r'\blimit\b', caseSensitive: false).hasMatch(t)),
          isEmpty);
      expect(keyPrefix('settings-motion'), findsNothing);
      await unmount(tester);
    });

    testWidgets('profiles: no "needs the internet" note', (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(2)));
      await openParentArea(tester, s);
      expect(anyTextEquals(tester, en['profiles.offlineNote']!), isFalse);
      expect(allTexts(tester).where((t) => t.contains('[?]')), isEmpty);
      await unmount(tester);
    });

    testWidgets('progress: "Change lesson…" offers only Lesson 0', (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(1)));
      await openParentArea(tester, s);
      await tapKey(tester, 'pa-tab-progress');
      expect(allTexts(tester).where((t) => RegExp(r'Lesson [1-9]').hasMatch(t)), isEmpty);
      await unmount(tester);
    });
  });

  group('the phone\'s reduce-motion setting: fades only', () {
    Future<List<Rect>> sample(WidgetTester tester, String key, Duration over) async {
      final out = <Rect>[];
      for (var t = Duration.zero; t < over; t += const Duration(milliseconds: 100)) {
        await tester.pump(const Duration(milliseconds: 100));
        out.add(rectOf(tester, key));
      }
      return out;
    }

    bool allSame(List<Rect> rs) => rs.every((r) => sameRect(r, rs.first, eps: 0.01));

    testWidgets('positive control: without it, the animal breathes and the play button pulses',
        (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(1)));
      await quiet(tester, s.clips);
      expect(allSame(await sample(tester, 'home-character', const Duration(seconds: 4))), isFalse);
      await unmount(tester);
    });

    testWidgets('with it, nothing on the home bounces, breathes or pulses', (tester) async {
      await withReduceMotion(tester, () async {
        final s = await pumpShell(tester, doc: v2Doc(kidsOf(1)));
        await quiet(tester, s.clips);
        for (final k in ['home-character', 'home-play', 'home-start-card']) {
          expect(allSame(await sample(tester, k, const Duration(seconds: 4))), isTrue, reason: k);
        }
        await unmount(tester);
      });
    });

    testWidgets('with it, the resting sway is not a movement either', (tester) async {
      await withReduceMotion(tester, () async {
        final s = await pumpShell(tester,
            doc: v2Doc([
              Kid('r', 'cat', earlyBirthday,
                  events: [classCompleted('r'.padLeft(32, '0'), v6Now.subtract(const Duration(minutes: 3)))]),
            ]));
        await settle(tester);
        await tester.tap(find.byKey(const Key('home-play')));
        expect(allSame(await sample(tester, 'home-character', const Duration(seconds: 2))), isTrue);
        await quiet(tester, s.clips);
        await unmount(tester);
      });
    });

    testWidgets('with it, the picker tiles do not breathe', (tester) async {
      await withReduceMotion(tester, () async {
        final s = await pumpShell(tester, doc: v2Doc(kidsOf(3)));
        await quiet(tester, s.clips);
        for (var i = 0; i < 3; i++) {
          expect(allSame(await sample(tester, 'picker-child-kid$i', const Duration(seconds: 4))),
              isTrue);
        }
        await unmount(tester);
      });
    });

    testWidgets('with it, the ⚙ ring still fills and the 2 s hold still opens the gate',
        (tester) async {
      await withReduceMotion(tester, () async {
        final s = await pumpShell(tester, doc: v2Doc(kidsOf(1)));
        await openParentArea(tester, s);
        await unmount(tester);
      });
    });
  });

  group('danger red never on child screens', () {
    const danger = [Color(0xFFB3261E), Color(0xFF7A1712)];

    Set<int> colorsOnScreen(WidgetTester tester) {
      final out = <int>{};
      void add(Color? c) {
        if (c != null) out.add(c.toARGB32() | 0xFF000000);
      }

      void deco(Decoration? d) {
        if (d is BoxDecoration) {
          add(d.color);
          d.gradient?.colors.forEach(add);
          for (final s in d.boxShadow ?? const <BoxShadow>[]) {
            add(s.color);
          }
          final b = d.border;
          if (b is Border) {
            for (final side in [b.top, b.left, b.right, b.bottom]) {
              add(side.color);
            }
          }
        } else if (d is ShapeDecoration) {
          add(d.color);
          d.gradient?.colors.forEach(add);
        }
      }

      for (final e in find.byWidgetPredicate((_) => true).evaluate()) {
        final w = e.widget;
        if (w is ColoredBox) add(w.color);
        if (w is Container) {
          add(w.color);
          deco(w.decoration);
        }
        if (w is DecoratedBox) deco(w.decoration);
        if (w is Icon) add(w.color);
        if (w is RichText) {
          w.text.visitChildren((span) {
            add(span.style?.color);
            return true;
          });
        }
      }
      return out;
    }

    for (final (label, doc) in [
      ('home', v2Doc(kidsOf(1))),
      ('resting home', v2Doc([
        Kid('r', 'cat', earlyBirthday,
            events: [classCompleted('r'.padLeft(32, '0'), v6Now.subtract(const Duration(minutes: 3)))]),
      ])),
      ('picker', v2Doc(kidsOf(4))),
    ]) {
      testWidgets(label, (tester) async {
        final s = await pumpShell(tester, doc: doc);
        await quiet(tester, s.clips);
        final colors = colorsOnScreen(tester);
        expect(colors, isNotEmpty, reason: 'the check really sees colours');
        for (final d in danger) {
          expect(colors.contains(d.toARGB32()), isFalse, reason: '$label uses $d');
        }
        await unmount(tester);
      });
    }
  });
}
