import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Screen 5 · Picker (preview v6 notes "picker" and its render code; spec v6
/// §5; ADR-003 rev 2 §2, §6). Pictures only. Up to 3 children: tiles 210
/// (tablet) / 170 (phone). 4–10: 140 (tablet) / max(112, band minimum)
/// (phone). At least 28 apart. Speaker = max(72, band minimum). The band is
/// the youngest live child's (sharedBand). Skipped with one child.
void main() {
  List<Kid> mixed(int n) => [
        for (var i = 0; i < n; i++)
          Kid('kid$i', animals[i % animals.length],
              birthdayFor(AgeBand.values[i % AgeBand.values.length]),
              nickname: 'Kid $i', playLanguage: v6Languages[i % 3]),
      ];

  testWidgets('one child: no picker, the child home opens straight away', (tester) async {
    final s = await pumpShell(tester, doc: v2Doc(kidsOf(1)));
    expect(keyPrefix('picker-child-'), findsNothing);
    expect(find.byKey(const Key('home-start-card')), findsOneWidget);
    await quiet(tester, s.clips);
    await unmount(tester);
  });

  for (final n in [2, 3, 4, 10]) {
    testWidgets('$n children: one tile each, pictures only (no text), "Who\'s playing?"',
        (tester) async {
      final s = await pumpShell(tester, doc: v2Doc(kidsOf(n)));
      for (var i = 0; i < n; i++) {
        expect(find.byKey(Key('picker-child-kid$i')), findsOneWidget);
      }
      expect(keysWithPrefix('picker-child-'), hasLength(n));
      expect(textsOutside(tester, [find.byKey(const Key('parent-icon'))]), isEmpty,
          reason: 'no names, no text on the picker');
      expect(s.clips.ids.first, 'picker.who');
      await quiet(tester, s.clips);
      await unmount(tester);
    });
  }

  testWidgets('the speaker says "Who\'s playing?" again', (tester) async {
    final s = await pumpShell(tester, doc: v2Doc(kidsOf(3)));
    await quiet(tester, s.clips);
    final before = s.clips.played.length;
    await tester.tap(find.byKey(const Key('picker-speaker')));
    await settle(tester);
    expect(s.clips.ids.skip(before), ['picker.who']);
    await quiet(tester, s.clips);
    await unmount(tester);
  });

  testWidgets('touching a tile says who it is (the animal, in that child\'s language), '
      'then opens that child\'s home', (tester) async {
    final kids = mixed(3);
    final s = await pumpShell(tester, doc: v2Doc(kids));
    await quiet(tester, s.clips);
    final k = kids[2];
    await tester.tap(find.byKey(Key('picker-child-${k.id}')));
    await settle(tester, 2);
    expect(s.clips.played.last.id, 'animal.${k.animal}');
    expect(s.clips.played.last.lang, k.playLanguage);
    expect(find.byKey(const Key('home-start-card')), findsNothing,
        reason: 'the home opens after the name is said');
    await quiet(tester, s.clips);
    expect(find.byKey(const Key('home-start-card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-play')));
    await settle(tester);
    await quiet(tester, s.clips);
    expect(lessonFor(k.id), findsOneWidget, reason: 'the class opens for that child');
    await unmount(tester);
  });

  /// The scrolling area around the tiles, or null when the picker does not
  /// scroll.
  Finder scrollAround(Finder tile) => find.ancestor(of: tile, matching: find.byType(Scrollable));

  /// Brings the tile fully on screen first: on a phone with 4–10 children
  /// the picker scrolls (preview v6: 200 + 5 rows × 112 + 4 × 28 + 40 = 912
  /// > 844, `overflow:auto`). Returns its rect on screen, and its rect in the
  /// scrolled content so tiles seen at different scroll positions can be
  /// compared.
  Future<(Rect, Rect)> tileRect(WidgetTester tester, String key) async {
    final f = find.byKey(Key(key));
    final anyScroll = find.byType(Scrollable);
    if (f.evaluate().isEmpty && anyScroll.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(f, 100, scrollable: anyScroll.first); // lazy grid
    }
    expect(f, findsOneWidget, reason: key);
    await tester.ensureVisible(f);
    await settle(tester, 3);
    final onScreen = tester.getRect(f);
    var scrolled = Offset.zero;
    final sc = scrollAround(f);
    if (sc.evaluate().isNotEmpty) {
      final p = tester.state<ScrollableState>(sc.first).position;
      scrolled = p.axis == Axis.vertical ? Offset(0, p.pixels) : Offset(p.pixels, 0);
    }
    return (onScreen, onScreen.shift(scrolled));
  }

  group('sizes (fixed numbers from the preview)', () {
    for (final e in v6Screens.entries) {
      for (final band in AgeBand.values) {
        for (final n in [3, 6, 10]) {
          testWidgets('${e.key}, youngest $band, $n children', (tester) async {
            // Everyone early, except one child in [band]: the youngest decides.
            final kids = [
              for (var i = 0; i < n; i++)
                Kid('kid$i', animals[i % animals.length],
                    i == n - 1 ? birthdayFor(band) : earlyBirthday),
            ];
            final s = await pumpShell(tester, doc: v2Doc(kids), size: e.value);
            await quiet(tester, s.clips);
            final few = n <= 3;

            // As the picker opens (before any scrolling).
            final spk = rectOf(tester, 'picker-speaker');
            final wantSpk = bandMin(band) > roundChildButtonFloor ? bandMin(band) : roundChildButtonFloor;
            expect(shortSide(spk), moreOrLessEquals(wantSpk, epsilon: 0.5), reason: 'speaker');
            final sc = scrollAround(find.byKey(Key('picker-child-${kids.first.id}')));
            expectChildTargets(tester, band,
                where: 'picker', viewport: sc.evaluate().isEmpty ? null : tester.getRect(sc.first));

            // Each tile, measured whole and fully on screen.
            final screen = Offset.zero & e.value;
            final rects = <Rect>[];
            for (final k in kids) {
              final (onScreen, inContent) = await tileRect(tester, 'picker-child-${k.id}');
              expect(screen.inflate(0.5).contains(onScreen.topLeft) &&
                      screen.inflate(0.5).contains(onScreen.bottomRight),
                  isTrue, reason: '${k.id} on screen: $onScreen');
              rects.add(inContent);
            }
            final want = few
                ? (isTablet(e.value) ? 210.0 : 170.0)
                : (isTablet(e.value) ? 140.0 : (bandMin(band) > 112 ? bandMin(band) : 112.0));
            for (final r in rects) {
              expect(r.width, moreOrLessEquals(want, epsilon: 0.5), reason: 'tile width');
              expect(r.height, moreOrLessEquals(want, epsilon: 0.5), reason: 'tile height');
              expect(shortSide(r), greaterThanOrEqualTo(bandMin(band)));
            }
            for (var i = 0; i < rects.length; i++) {
              for (var j = i + 1; j < rects.length; j++) {
                expect(edgeGap(rects[i], rects[j]), greaterThanOrEqualTo(pickerGap - 0.01),
                    reason: 'tiles $i and $j at least $pickerGap apart');
              }
            }
            await unmount(tester);
          });
        }
      }
    }
  });
}
