import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';
import '../support/v8.dart';

/// Screens 3 (Add child) and 10 (Edit): what the parent reads in the birthday
/// boxes and the band sentence under them. Found while verifying the v6 phase
/// 1 + v8 build against the board-approved previews (LIO-103):
/// - preview v8 (`liora-ui-preview-v8.html` on LIO-77, sha256
///   d456d973…e267901c) states "Age over 8 (no note)" and "Year list": the
///   year box shows the whole year ("2017") on phone and tablet;
/// - the same states give the Early school sentence a real band note ("…in
///   the Early school band: the biggest band, for ages 5 and up."), never the
///   band name a second time.
///
/// The boxes are measured with the app's own fonts (pubspec `fonts:`), not the
/// test font, so a box that fits on a device passes and one that cuts the
/// year off ("20…") fails.
Future<void> loadAppFonts() async {
  const families = {
    'Baloo 2': ['assets/fonts/Baloo2[wght].ttf'],
    'Nunito': ['assets/fonts/Nunito[wght].ttf'],
    'M PLUS Rounded 1c': [
      'assets/fonts/MPLUSRounded1c-Regular.ttf',
      'assets/fonts/MPLUSRounded1c-Bold.ttf',
      'assets/fonts/MPLUSRounded1c-ExtraBold.ttf',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }
}

/// Every paragraph inside [box] shows its whole text: nothing is cut off or
/// replaced with an ellipsis.
void expectWholeText(WidgetTester tester, Finder box, String where) {
  final paragraphs = [
    for (final e in find.descendant(of: box, matching: find.byType(RichText)).evaluate())
      e.renderObject! as RenderParagraph,
  ];
  expect(paragraphs, isNotEmpty, reason: '$where: the box shows text');
  for (final p in paragraphs) {
    final text = p.text.toPlainText();
    expect(p.didExceedMaxLines, isFalse, reason: '$where: "$text" is cut off');
    expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 0.5),
        reason: '$where: "$text" needs ${p.getMaxIntrinsicWidth(double.infinity)} '
            'but has ${p.size.width}');
  }
}

void main() {
  setUpAll(loadAppFonts);

  const sizes = {'phone': Size(390, 844), 'tablet': Size(1024, 768)};

  Future<Shell> pumpAddChild(WidgetTester tester, Size size, String lang) async {
    final s = await pumpShell(tester,
        doc: v2Doc(const [], parentLanguage: lang), size: size, deviceLanguage: lang);
    await quiet(tester, s.clips);
    expect(find.byKey(const Key('addchild-save')), findsOneWidget);
    return s;
  }

  group('3 · Add child: the birthday boxes show the whole value', () {
    for (final lang in v6Languages) {
      for (final sz in sizes.entries) {
        testWidgets('${sz.key}, $lang: day, month and year are never cut off', (tester) async {
          final s = await pumpAddChild(tester, sz.value, lang);
          await tapKey(tester, 'addchild-animal-bear');
          await quiet(tester, s.clips);
          // The widest values: a two-digit day, the longest month, a year.
          await pickBirthday(tester, 28, 12, 2017);
          for (final part in ['day', 'month', 'year']) {
            expectWholeText(tester, find.byKey(Key('birthday-$part')), '${sz.key} $lang $part');
          }
          await unmount(tester);
        });
      }
    }
  });

  group('3 · Add child: the band sentence names the band once', () {
    final cases = {
      AgeBand.toddler: (14, 3, 2024),
      AgeBand.preschool: (2, 8, 2022),
      AgeBand.early: (20, 10, 2017), // 9 years old: over 8, no note
    };
    for (final lang in v6Languages) {
      final st = v6Strings(lang);
      for (final c in cases.entries) {
        testWidgets('$lang, ${c.key.name}: the band name is not repeated as its own band note',
            (tester) async {
          final s = await pumpAddChild(tester, const Size(1024, 768), lang);
          await tapKey(tester, 'addchild-animal-bear');
          await quiet(tester, s.clips);
          await tester.ensureVisible(find.byKey(const Key('addchild-nickname')));
          await tester.enterText(find.byKey(const Key('addchild-nickname')), 'Leo');
          await settle(tester);
          await pickBirthday(tester, c.value.$1, c.value.$2, c.value.$3);
          expect(ageBandFor(FullDate(c.value.$3, c.value.$2, c.value.$1), v6Now), c.key);

          final band = st['band.${c.key.name}']!;
          final sentences = [for (final t in allTexts(tester)) if (t.contains(band)) t];
          expect(sentences, hasLength(1), reason: 'one band sentence: ${allTexts(tester)}');
          expect(band.allMatches(sentences.single).length, 1,
              reason: 'the band name shows once, not again as the band note: "${sentences.single}"');
          await unmount(tester);
        });
      }
    }
  });
}
