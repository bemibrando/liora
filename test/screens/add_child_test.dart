import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Screen 3 · Add child (preview v6 notes "addchild"; spec v6 §3; ADR-003
/// rev 2 §1, §7). Animal, optional nickname, FULL birthday (day, month,
/// year), play language, start lesson L0; age and band shown.
///
/// Held until the board approves LIO-77 (CTO, 4 Dec): the age note for ages
/// outside 1½–8 and the birthday picker range. Ages outside the range are
/// covered at store level in profile_store_test.dart (never blocked).
Future<void> pickBirthday(WidgetTester tester, int d, int m, int y) async {
  Future<void> pick(String field, String option) async {
    await tester.ensureVisible(find.byKey(Key(field)));
    await tester.tap(find.byKey(Key(field)));
    await settle(tester);
    final o = find.byKey(Key(option));
    await tester.ensureVisible(o);
    await tester.tap(o);
    await settle(tester);
  }

  await pick('birthday-day', 'birthday-day-$d');
  await pick('birthday-month', 'birthday-month-$m');
  await pick('birthday-year', 'birthday-year-$y');
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

void main() {
  final en = v6Strings('en');

  /// Setup is done and there is no child yet: the app opens on Add child.
  Future<Shell> pumpAddChild(WidgetTester tester,
      {Size size = const Size(390, 844), String lang = 'en'}) async {
    final s = await pumpShell(tester, doc: v2Doc(const [], parentLanguage: lang), size: size);
    await quiet(tester, s.clips);
    expect(find.byKey(const Key('addchild-save')), findsOneWidget);
    return s;
  }

  testWidgets('the six animals, the nickname, the birthday pickers, the three play '
      'languages and Lesson 0 as the start lesson', (tester) async {
    final s = await pumpAddChild(tester);
    for (final a in Animal.values) {
      expect(find.byKey(Key('addchild-animal-${a.name}')), findsOneWidget, reason: a.name);
    }
    expect(find.byKey(const Key('addchild-nickname')), findsOneWidget);
    expect(find.byKey(const Key('birthday-field')), findsOneWidget);
    for (final k in ['birthday-day', 'birthday-month', 'birthday-year']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: 'full date: $k');
    }
    for (final code in v6Languages) {
      expect(find.byKey(Key('addchild-lang-$code')), findsOneWidget, reason: code);
    }
    expect(anyTextEquals(tester, en['add.lesson0']!), isTrue,
        reason: 'every child starts at Lesson 0 (board, 3 Dec)');
    expect(s.files.json(progressFile)['profiles'], isEmpty);
    await unmount(tester);
  });

  testWidgets('saving stores animal, nickname, full birthday, play language and L0',
      (tester) async {
    final s = await pumpAddChild(tester);
    await tapKey(tester, 'addchild-animal-cat');
    await tester.enterText(find.byKey(const Key('addchild-nickname')), 'Bia');
    await settle(tester);
    await pickBirthday(tester, 14, 3, 2024);
    await tapKey(tester, 'addchild-lang-pt-BR');
    await tapKey(tester, 'addchild-save');
    await quiet(tester, s.clips);

    final kids = await s.store.list();
    expect(kids, hasLength(1));
    final k = kids.single;
    expect(k.animal, Animal.cat);
    expect(k.nickname, 'Bia');
    final b = k.birthday as FullDate;
    expect([b.year, b.month, b.day], [2024, 3, 14]);
    expect(k.playLanguage, 'pt-BR');
    expect(k.startLesson, 'L0');
    await unmount(tester);
  });

  testWidgets('the nickname is optional', (tester) async {
    final s = await pumpAddChild(tester);
    await tapKey(tester, 'addchild-animal-owl');
    await pickBirthday(tester, 2, 8, 2022);
    await tapKey(tester, 'addchild-lang-en');
    await tapKey(tester, 'addchild-save');
    await quiet(tester, s.clips);
    final k = (await s.store.list()).single;
    expect(k.nickname, isNull);
    expect(k.startLesson, 'L0');
    await unmount(tester);
  });

  testWidgets('after the birthday, the age and the band are shown (toddler example from '
      'the preview: "Bia is 2 years old … voice only, no text")', (tester) async {
    final s = await pumpAddChild(tester);
    await tapKey(tester, 'addchild-animal-cat');
    await tester.enterText(find.byKey(const Key('addchild-nickname')), 'Bia');
    await settle(tester);
    await pickBirthday(tester, 14, 3, 2024); // 2 y 8 m on 4 Dec 2026
    final p = templatePattern(en['add.ageOther']!,
        {'name': 'Bia', 'age': 2, 'bandNote': en['add.bandNote.toddler']!});
    expect(anyTextMatches(tester, p), isTrue, reason: 'texts: ${allTexts(tester)}');
    await quiet(tester, s.clips);
    await unmount(tester);
  });

  testWidgets('touching an animal says its name', (tester) async {
    final s = await pumpAddChild(tester);
    await tapKey(tester, 'addchild-animal-fox');
    expect(s.clips.ids, contains('animal.fox'));
    await quiet(tester, s.clips);
    await unmount(tester);
  });

  testWidgets('the old progress record becomes the first child: Add child fills it',
      (tester) async {
    final s = await pumpShell(tester, doc: v1Doc());
    await quiet(tester, s.clips);
    // v1 has no finished setup, so Welcome comes first; finish it.
    if (find.byKey(const Key('welcome-lang-en')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('welcome-lang-en')));
      await settle(tester);
      await quiet(tester, s.clips);
    }
    expect(find.byKey(const Key('addchild-save')), findsOneWidget,
        reason: 'the migrated profile waits for details on Add child');
    await tapKey(tester, 'addchild-animal-cat');
    await pickBirthday(tester, 14, 3, 2024);
    await tapKey(tester, 'addchild-lang-pt-BR');
    await tapKey(tester, 'addchild-save');
    await quiet(tester, s.clips);
    final k = (await s.store.list()).single;
    expect(k.migratedFromV1, isTrue);
    final saved = s.files.json(progressFile)['profiles'][k.id] as Map;
    expect([for (final e in saved['events'] as List) (e as Map)['id']], containsAll(v1EventIds));
    await unmount(tester);
  });

  for (final e in v6Screens.entries) {
    for (final lang in v6Languages) {
      testWidgets('${e.key}, $lang: targets at least 48, animal tiles '
          '${isTablet(e.value) ? 72 : 64}', (tester) async {
        final s = await pumpAddChild(tester, size: e.value, lang: lang);
        expectGrownUpTargets(tester, where: 'add child');
        final tile = isTablet(e.value) ? 72.0 : 64.0;
        for (final a in Animal.values) {
          expect(shortSide(rectOf(tester, 'addchild-animal-${a.name}')),
              greaterThanOrEqualTo(tile - 0.5), reason: a.name);
        }
        await quiet(tester, s.clips);
        await unmount(tester);
      });
    }
  }
}
