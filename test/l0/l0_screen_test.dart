// AC-L0-6: no timers, scores, text to read or failure language.
// Preview v6 screen 7 (handoff-spec-v6 "Lesson 0 class look"): character, edge arrows,
// lesson card, count circles, today's target. LIO-41: Liora tap bands, not 44 pt.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l0.dart';

/// Visits every step once (and the sticker state) and runs [check] on each.
Future<void> eachStep(L0Harness h, Future<void> Function(int step) check) async {
  for (var s = 1; s <= 9; s++) {
    if (h.step != s) await h.playTo(s);
    await h.wait(const Duration(milliseconds: 300));
    if (s == 1) expect(h.step, 1, reason: 'still on the opening');
    await check(s);
    if (s == 4 || s == 7) {
      // Also look at a count with circles on screen.
      await h.calm();
      await h.tapAt(h.size.center(Offset.zero));
      await h.wait(const Duration(milliseconds: 200));
      await check(s);
    }
  }
}

void main() {
  for (final lang in l0Languages) {
    for (final size in [phone, tablet]) {
      final where = '$lang ${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('$where: no text on steps 1–8; on step 9 only the day numbers', (tester) async {
        final h = await pumpL0(tester, lang: lang, size: size);
        await eachStep(h, (s) async {
          final t = h.texts();
          if (s < 9) {
            expect(t, isEmpty, reason: 'step $s shows text: $t');
          } else {
            expect(t.where((x) => !RegExp(r'^\d{1,2}$').hasMatch(x)), isEmpty,
                reason: 'step 9 shows more than day numbers: $t');
          }
        });
        await h.tapToday();
        await h.wait(const Duration(milliseconds: 300));
        expect(h.texts().where((x) => !RegExp(r'^\d{1,2}$').hasMatch(x)), isEmpty);
        await h.close();
      });

      testWidgets('$where: every touch target meets the toddler band (112), 24 apart; only the '
          '⚙ is smaller; today is 112 × 112', (tester) async {
        final sem = tester.ensureSemantics();
        final h = await pumpL0(tester, lang: lang, size: size);
        await eachStep(h, (s) async => expectClassTargets(h, AgeBand.toddler, 'step $s'));
        final today = tester.getRect(find.byKey(const Key('l0-today')));
        expect(today.width, moreOrLessEquals(todayTarget, epsilon: 0.5));
        expect(today.height, moreOrLessEquals(todayTarget, epsilon: 0.5));
        expect(tapTargets(tester).where((t) => _same(t.rect, today)), isNotEmpty,
            reason: "today's 112 × 112 box is the touch area");
        await h.close();
        sem.dispose();
      });
    }
  }

  for (final band in [AgeBand.preschool, AgeBand.early]) {
    testWidgets('$band: targets meet the band minimum; today is still 112 × 112', (tester) async {
      final sem = tester.ensureSemantics();
      final h = await pumpL0(tester, band: band, size: tablet);
      await eachStep(h, (s) async => expectClassTargets(h, band, 'step $s'));
      expect(tester.getSize(find.byKey(const Key('l0-today'))), const Size(112, 112));
      await h.close();
      sem.dispose();
    });
  }

  for (final size in [phone, tablet]) {
    final where = '${size.width.toInt()}x${size.height.toInt()}';
    final arrow = size == phone ? arrowPhone : arrowTablet;

    testWidgets('$where: edge arrows (${arrow.toInt()} pt) only on a side that works',
        (tester) async {
      final h = await pumpL0(tester, size: size);
      await eachStep(h, (s) async {
        final left = h.has('l0-arrow-left'), right = h.has('l0-arrow-right');
        final expected = switch (s) {
          2 || 5 => (false, true),
          3 || 6 => (true, true),
          _ => (false, false),
        };
        expect((left, right), expected, reason: 'step $s arrows (left, right)');
        for (final k in ['l0-arrow-left', 'l0-arrow-right']) {
          if (!h.has(k)) continue;
          final r = tester.getRect(find.byKey(Key(k)));
          expect(shortSide(r), moreOrLessEquals(arrow, epsilon: 0.5), reason: 'step $s $k');
          expect(k == 'l0-arrow-left' ? r.center.dx < size.width / 2 : r.center.dx > size.width / 2,
              isTrue, reason: 'step $s $k on its own side');
        }
      });
      await h.close();
    });

    testWidgets('$where: the character only on the opening, celebration and calendar',
        (tester) async {
      final h = await pumpL0(tester, size: size);
      await eachStep(h, (s) async {
        expect(h.has('l0-character'), characterSteps.contains(s), reason: 'step $s');
      });
      await h.close();
    });

    testWidgets('$where: the white lesson card only on the shape and count steps',
        (tester) async {
      final h = await pumpL0(tester, size: size);
      await eachStep(h, (s) async {
        expect(h.has('l0-card'), [...shapeSteps, ...countSteps].contains(s), reason: 'step $s');
      });
      await h.close();
    });
  }

  testWidgets('a whole class shows no timer, score, star count or streak', (tester) async {
    final h = await pumpL0(tester);
    await eachStep(h, (s) async {
      for (final t in h.texts()) {
        expect(RegExp(r'[:/%★☆]|\d\s*s\b').hasMatch(t), isFalse, reason: 'step $s: "$t"');
      }
    });
    await h.close();
  });
}

bool _same(Rect a, Rect b, {double eps = 1.0}) =>
    (a.left - b.left).abs() <= eps &&
    (a.top - b.top).abs() <= eps &&
    (a.right - b.right).abs() <= eps &&
    (a.bottom - b.bottom).abs() <= eps;

/// LIO-41 rules 1, 2 and 4 on a class step. The side halves and the count area are
/// touch areas the size of half the screen or more; the 24 pt gap rule is for
/// buttons, so those large areas are not checked against each other.
void expectClassTargets(L0Harness h, AgeBand band, String where) {
  final min = bandMin(band);
  final screen = h.size.width * h.size.height;
  final icon = find.byKey(const Key('parent-icon'));
  Rect? iconRect;
  if (icon.evaluate().isNotEmpty) {
    iconRect = h.tester.getRect(icon);
    expect(iconRect.size, const Size(parentIconSize, parentIconSize), reason: '$where ⚙');
  }
  final targets = tapTargets(h.tester);
  final small = [
    for (final t in targets)
      if (shortSide(t.rect) < min - 0.01 && !(iconRect != null && _same(t.rect, iconRect, eps: 2)))
        t
  ];
  expect(small, isEmpty, reason: '$where: below $min for $band: $small');
  final buttons = [for (final t in targets) if (t.rect.width * t.rect.height < screen * 0.25) t];
  for (var i = 0; i < buttons.length; i++) {
    for (var j = i + 1; j < buttons.length; j++) {
      final a = buttons[i].rect, b = buttons[j].rect;
      if (_same(a, b, eps: 2)) continue; // one control, two nodes
      expect(edgeGap(a, b), greaterThanOrEqualTo(minGap - 0.01),
          reason: '$where: $minGap between ${buttons[i]} and ${buttons[j]}');
    }
  }
}
