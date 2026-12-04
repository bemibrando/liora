import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';
import '../support/v8.dart';

/// v8 under-1½ note, once per child, and the birthday year list, on screens 3
/// (Add child) and 10 (Edit). Sources: board-approved preview v8
/// (`liora-ui-preview-v8.html` on LIO-77, sha256 d456d973…e267901c, states
/// "Age under 1½", "Under 1½, note already seen", "Age over 8 (no note)",
/// "Year list", "Edit: age under 1½", "Edit: age over 8"); `v8-design` §1, §3
/// and §6 on LIO-85 (CTO-approved on LIO-89); CTO additions N13 and Y3 and
/// Sol's accessibility read (LIO-91). Replaces the v7 age note: v8 has no
/// over-8 note and no age line.
///
/// Today is 4 Dec 2026. Lia, born 9 Jun 2025, is 17 months old (under 1½).
///
/// Held (LIO-88, Mei): the completeness check for `add.ageNote.title`,
/// `add.ageNote.under` and `add.ageNote.underNoName`. These tests read those
/// keys from the language files; if Mei renames them, only [titleKey],
/// [underKey] and [underNoNameKey] change.
const titleKey = 'add.ageNote.title';
const underKey = 'add.ageNote.under';
const underNoNameKey = 'add.ageNote.underNoName';

/// Danger red from tokens.css v2 (`--danger-600`, `--danger-800`), written
/// as fixed values so a token change cannot hide it.
const dangerColors = [Color(0xFFB3261E), Color(0xFF7A1712)];

const liaBirthday = (9, 6, 2025); // 17 completed months on 4 Dec 2026
const olderBirthday = (9, 6, 2024); // 2 y 5 m

final noteFinder = find.byKey(const Key('age-note'));

String norm(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Every visible semantics node with its rectangle on screen.
List<(SemanticsData, Rect)> semanticsNodes(WidgetTester tester) {
  final owner = tester.binding.renderViews.first.owner?.semanticsOwner;
  expect(owner, isNotNull, reason: 'semantics are on by default in testWidgets');
  final out = <(SemanticsData, Rect)>[];
  void visit(SemanticsNode n, Matrix4 parent) {
    final m = n.transform == null ? parent : (parent.clone()..multiply(n.transform!));
    final d = n.getSemanticsData();
    if (!d.flagsCollection.isHidden) out.add((d, MatrixUtils.transformRect(m, n.rect)));
    n.visitChildren((c) {
      visit(c, m);
      return true;
    });
  }

  visit(owner!.rootSemanticsNode!, Matrix4.identity());
  return out;
}

List<(SemanticsData, Rect)> liveRegions(WidgetTester tester) =>
    [for (final n in semanticsNodes(tester)) if (n.$1.flagsCollection.isLiveRegion) n];

/// Live regions that read the note's title.
List<(SemanticsData, Rect)> noteLiveRegions(WidgetTester tester, Map<String, String> s) => [
      for (final n in liveRegions(tester))
        if (norm(n.$1.label).contains(norm(s[titleKey]!))) n,
    ];

bool titleOnScreen(WidgetTester tester, Map<String, String> s) =>
    allTexts(tester).any((t) => norm(t).contains(norm(s[titleKey]!)));

String noteBody(Map<String, String> s, String? name) =>
    name == null || name.isEmpty ? s[underNoNameKey]! : fill(s[underKey]!, {'name': name});

/// Colours used by the widgets in [root] (itself included).
Set<int> colorsIn(WidgetTester tester, Finder root) {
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

  final all = find.descendant(of: root, matching: find.byWidgetPredicate((_) => true), matchRoot: true);
  for (final e in all.evaluate()) {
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

/// The note is on screen: title and body, a polite live region whose label
/// is title plus body, the icon left out of semantics, no tap target, no
/// danger colour, no error semantics.
void expectNoteShown(WidgetTester tester, Map<String, String> s, {String? name, String where = ''}) {
  expect(noteFinder, findsOneWidget, reason: '$where: the note is shown');
  final title = s[titleKey]!, body = noteBody(s, name);
  final text = norm(allTexts(tester, noteFinder).join(' '));
  expect(text.contains(norm(title)), isTrue, reason: '$where: title in "$text"');
  expect(text.contains(norm(body)), isTrue, reason: '$where: body in "$text"');

  // N11: one live region, its label is title plus body (nothing else, so the
  // info icon is not read).
  final regions = noteLiveRegions(tester, s);
  expect(regions, hasLength(1), reason: '$where: exactly one live region for the note');
  expect(norm(regions.single.$1.label), norm('$title $body'),
      reason: '$where: the live region reads title plus body only');

  // Sol (N1): no other labelled node inside the note (the icon is excluded).
  final noteRect = tester.getRect(noteFinder);
  final extra = [
    for (final n in semanticsNodes(tester))
      if (n.$1.label.trim().isNotEmpty &&
          !n.$1.flagsCollection.isLiveRegion &&
          noteRect.inflate(1).contains(n.$2.topLeft) &&
          noteRect.inflate(1).contains(n.$2.bottomRight))
        n.$1.label,
  ];
  expect(extra, isEmpty, reason: '$where: nothing else in the note is read: $extra');

  // Sol (N1): the note adds no tap target.
  final inNote = [for (final t in tapTargets(tester)) if (t.rect.overlaps(noteRect.deflate(1))) t];
  expect(inNote, isEmpty, reason: '$where: no tap target in the note: $inNote');

  // N1: information, not an error.
  final colors = colorsIn(tester, noteFinder);
  expect(colors, isNotEmpty, reason: '$where: the check really sees the note colours');
  for (final d in dangerColors) {
    expect(colors.contains(d.toARGB32()), isFalse, reason: '$where: the note uses danger $d');
  }
  expectNoErrorSemantics(tester, where: where);
}

/// No note: no `age-note`, no title text, no live region for it.
void expectNoNote(WidgetTester tester, Map<String, String> s, {String where = ''}) {
  expect(noteFinder, findsNothing, reason: '$where: no note');
  expect(titleOnScreen(tester, s), isFalse, reason: '$where: no note title anywhere');
  expect(noteLiveRegions(tester, s), isEmpty, reason: '$where: no live region for the note');
}

void expectNoErrorSemantics(WidgetTester tester, {String where = ''}) {
  final invalid = [
    for (final n in semanticsNodes(tester))
      if (n.$1.validationResult == SemanticsValidationResult.invalid) n.$1.label,
  ];
  expect(invalid, isEmpty, reason: '$where: nothing is marked invalid: $invalid');
}

/// The Toddler band sentence for a 1-year-old ("Lia is 1 year old, so Lia is
/// in the Toddler band: voice only, no text. …").
RegExp toddlerSentence(Map<String, String> s, String name) =>
    templatePattern(s['add.ageOne']!, {'name': name, 'age': 1, 'bandNote': s['add.bandNote.toddler']!});

void main() {
  final strings = {for (final l in v6Languages) l: v6Strings(l)};
  final en = strings['en']!;

  /// Setup is done and there is no child yet: the app opens on Add child.
  Future<Shell> pumpAddChild(WidgetTester tester,
      {Size size = const Size(390, 844), String lang = 'en', DateTime? now}) async {
    final s = await pumpShell(tester,
        doc: v2Doc(const [], parentLanguage: lang), size: size, now: now, deviceLanguage: lang);
    await quiet(tester, s.clips);
    expect(find.byKey(const Key('addchild-save')), findsOneWidget);
    return s;
  }

  Future<void> nickname(WidgetTester tester, String key, String name) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.enterText(find.byKey(Key(key)), name);
    await settle(tester);
  }

  /// Fills Add child; the birthday last, so the note shows on screen.
  Future<void> fillAddChild(WidgetTester tester, Shell s,
      {String animal = 'rabbit', String? name = 'Lia', (int, int, int) birthday = liaBirthday}) async {
    await tapKey(tester, 'addchild-animal-$animal');
    await quiet(tester, s.clips);
    if (name != null) await nickname(tester, 'addchild-nickname', name);
    await tapKey(tester, 'addchild-lang-en');
    await pickBirthday(tester, birthday.$1, birthday.$2, birthday.$3);
  }

  Future<void> continueAddChild(WidgetTester tester, Shell s) async {
    await tapKey(tester, 'addchild-save');
    await quiet(tester, s.clips);
    expect(find.byKey(const Key('addchild-save')), findsNothing, reason: 'Continue moved on');
  }

  Map<String, dynamic> stored(Shell s, String id) =>
      (s.files.json(progressFile)['profiles'] as Map<String, dynamic>)[id] as Map<String, dynamic>;

  Future<Shell> pumpParentArea(WidgetTester tester, List<Kid> kids,
      {String parent = 'en', Size size = const Size(390, 844), Map<String, bool> seen = const {}}) async {
    final s = await pumpShell(tester,
        doc: withAgeNoteSeen(v2Doc(kids, parentLanguage: parent), seen), size: size);
    await openParentArea(tester, s, lang: parent);
    return s;
  }

  Future<void> openEdit(WidgetTester tester, String id) async {
    await tapKey(tester, 'pa-tab-profiles');
    await tapKey(tester, 'profile-edit-$id');
    expect(find.byKey(const Key('profile-edit-save')), findsOneWidget, reason: 'Edit is open');
  }

  Future<void> saveEdit(WidgetTester tester, Shell s) async {
    await tapKey(tester, 'profile-edit-save');
    await quiet(tester, s.clips);
    expect(find.byKey(const Key('profile-edit-save')), findsNothing, reason: 'Save closed Edit');
  }

  Future<void> backFromEdit(WidgetTester tester, Shell s) async {
    await tapKey(tester, 'profile-edit-back');
    await quiet(tester, s.clips);
    expect(find.byKey(const Key('profile-edit-save')), findsNothing, reason: 'back closed Edit');
  }

  group('3 · Add child: the under-1½ note', () {
    testWidgets('N1: under 1½: note shown; Continue enabled; band Toddler; no danger colour or '
        'error semantics', (tester) async {
      final s = await pumpAddChild(tester);
      await fillAddChild(tester, s);
      expectNoteShown(tester, en, name: 'Lia', where: 'N1');
      expect(tester.getSemantics(find.byKey(const Key('addchild-save'))),
          isSemantics(isEnabled: true), reason: 'Continue is never disabled by age');
      expect(ageBandFor(FullDate(2025, 6, 9), v6Now), AgeBand.toddler);
      await continueAddChild(tester, s);
      expect((await s.store.list()).single.birthday, isA<FullDate>());
      expect(ageBandFor((await s.store.list()).single.birthday, v6Now), AgeBand.toddler);
      await unmount(tester);
    });

    testWidgets('N2: on the same screen, 1½ or more hides it, under 1½ shows it again '
        '(nothing stored yet)', (tester) async {
      final s = await pumpAddChild(tester);
      await fillAddChild(tester, s);
      expectNoteShown(tester, en, name: 'Lia', where: 'under');
      await pickBirthdayPart(tester, 'year', olderBirthday.$3);
      expectNoNote(tester, en, where: '2 y 5 m');
      await pickBirthdayPart(tester, 'year', liaBirthday.$3);
      expectNoteShown(tester, en, name: 'Lia', where: 'under again');
      expect(s.files.json(progressFile)['profiles'], isEmpty, reason: 'nothing saved before Continue');
      await unmount(tester);
    });

    testWidgets('N3: Continue with under 1½ stores ageNoteSeen = true; Edit then shows no note, '
        'only the band sentence', (tester) async {
      final s = await pumpAddChild(tester);
      await fillAddChild(tester, s);
      await continueAddChild(tester, s);
      final lia = (await s.store.list()).single;
      expect(lia.ageNoteSeen, isTrue);
      expect(stored(s, lia.id)['ageNoteSeen'], isTrue);

      await openParentArea(tester, s);
      tester.takeAnnouncements();
      await openEdit(tester, lia.id);
      expectNoNote(tester, en, where: 'Edit, already seen');
      expect(anyTextMatches(tester, toddlerSentence(en, 'Lia')), isTrue,
          reason: 'the band sentence: ${allTexts(tester)}');
      // Still under 1½ after another change on the same screen: still no note.
      await pickBirthdayPart(tester, 'day', 10);
      expectNoNote(tester, en, where: 'Edit, day changed');
      expect(tester.takeAnnouncements(), isEmpty, reason: 'nothing is announced');
      await unmount(tester);
    });

    testWidgets('N4: Continue with 1½ or more after seeing the note keeps the flag false; a later '
        'Edit with under 1½ shows the note', (tester) async {
      final s = await pumpAddChild(tester);
      await fillAddChild(tester, s);
      expectNoteShown(tester, en, name: 'Lia', where: 'seen on Add child');
      await pickBirthdayPart(tester, 'year', olderBirthday.$3);
      await continueAddChild(tester, s);
      final lia = (await s.store.list()).single;
      expect(lia.ageNoteSeen, isFalse);
      expect(stored(s, lia.id)['ageNoteSeen'] ?? false, isFalse);

      await openParentArea(tester, s);
      await openEdit(tester, lia.id);
      expectNoNote(tester, en, where: 'Edit, 2 y 5 m');
      await pickBirthdayPart(tester, 'year', liaBirthday.$3);
      expectNoteShown(tester, en, name: 'Lia', where: 'Edit, under 1½');
      await unmount(tester);
    });

    testWidgets('N7: exactly 18 completed months: no note; 17: note', (tester) async {
      final s = await pumpAddChild(tester);
      await fillAddChild(tester, s, birthday: (4, 6, 2025));
      expectNoNote(tester, en, where: '18 months (4 Jun 2025)');
      await pickBirthdayPart(tester, 'day', 5);
      expectNoteShown(tester, en, name: 'Lia', where: '17 months (5 Jun 2025)');
      await pickBirthdayPart(tester, 'day', 4);
      expectNoNote(tester, en, where: '18 months again');
      await unmount(tester);
    });

    testWidgets('N8: over 8 (9 years): no note, only the band sentence; Early school',
        (tester) async {
      final s = await pumpAddChild(tester);
      await fillAddChild(tester, s, name: 'Leo', birthday: (20, 10, 2017));
      expectNoNote(tester, en, where: '9 years');
      expect(anyTextMatches(tester, templatePattern(en['add.ageOther']!, {'name': 'Leo', 'age': 9})),
          isTrue, reason: 'the band sentence: ${allTexts(tester)}');
      await continueAddChild(tester, s);
      final leo = (await s.store.list()).single;
      expect(ageBandFor(leo.birthday, v6Now), AgeBand.early);
      expect(leo.ageNoteSeen, isFalse);
      await unmount(tester);
    });

    for (final lang in v6Languages) {
      testWidgets('N10, $lang: with a nickname the body names the child; without one it is the '
          'no-name body', (tester) async {
        final st = strings[lang]!;
        final s = await pumpAddChild(tester, lang: lang);
        await fillAddChild(tester, s);
        expectNoteShown(tester, st, name: 'Lia', where: '$lang, name');
        await unmount(tester);

        final t = await pumpAddChild(tester, lang: lang);
        await fillAddChild(tester, t, name: null);
        expectNoteShown(tester, st, name: null, where: '$lang, no name');
        await unmount(tester);
      });
    }

    testWidgets('N11: the live region exists only while the note shows; nothing is announced; '
        'no sound', (tester) async {
      final s = await pumpAddChild(tester);
      await tapKey(tester, 'addchild-animal-rabbit');
      await quiet(tester, s.clips);
      await nickname(tester, 'addchild-nickname', 'Lia');
      await pickBirthdayPart(tester, 'day', liaBirthday.$1);
      await pickBirthdayPart(tester, 'month', liaBirthday.$2);
      expect(noteLiveRegions(tester, en), isEmpty, reason: 'no year yet: no live region');
      tester.takeAnnouncements();
      final clipsBefore = s.clips.played.length;

      await pickBirthdayPart(tester, 'year', liaBirthday.$3);
      expectNoteShown(tester, en, name: 'Lia', where: 'shown');
      expect(tester.takeAnnouncements(), isEmpty,
          reason: 'a polite live region, never SemanticsService announcements');
      expect(s.clips.played.length, clipsBefore, reason: 'no sound and no voice clip: ${s.clips.played}');

      await pickBirthdayPart(tester, 'year', olderBirthday.$3);
      expect(noteLiveRegions(tester, en), isEmpty, reason: 'the live region goes with the note');
      expect(tester.takeAnnouncements(), isEmpty);
      expect(s.clips.played.length, clipsBefore);
      await unmount(tester);
    });

    // CTO (LIO-93): phase 1 has no route back to screen 3 for a saved child.
    // A saved child is changed on Edit (screen 10, N3 on Edit above).
    group('N13: Add child uses the stored flag of the profile it is editing', () {
      /// The Add-child entry point for a profile already in the file (the
      /// migrated v1 profile, which waits for details): the app opens on
      /// screen 3 for it.
      Future<Shell> pumpAddChildFor(WidgetTester tester, Map<String, dynamic> doc) async {
        final s = await pumpShell(tester, doc: doc);
        await quiet(tester, s.clips);
        if (find.byKey(const Key('welcome-lang-en')).evaluate().isNotEmpty) {
          await tapKey(tester, 'welcome-lang-en');
          await quiet(tester, s.clips);
        }
        expect(find.byKey(const Key('addchild-save')), findsOneWidget, reason: 'the app opens on screen 3');
        return s;
      }

      testWidgets('an unsaved profile is false: the migrated v1 profile shows the note on Add child',
          (tester) async {
        final s = await pumpAddChildFor(tester, v1Doc(language: 'en'));
        await fillAddChild(tester, s);
        expectNoteShown(tester, en, name: 'Lia', where: 'migrated profile, not saved yet');
        await continueAddChild(tester, s);
        final lia = (await s.store.list()).single;
        expect(lia.migratedFromV1, isTrue);
        expect(lia.ageNoteSeen, isTrue, reason: 'Continue with under 1½ sets it');
        await unmount(tester);
      });

      testWidgets('(a) after Continue, the system back button on child home does not open screen 3',
          (tester) async {
        final s = await pumpAddChild(tester);
        await fillAddChild(tester, s);
        await continueAddChild(tester, s);
        expect(find.byKey(const Key('home-start-card')), findsOneWidget, reason: 'on child home');

        await tester.binding.handlePopRoute(); // the system back button
        await settle(tester);
        await quiet(tester, s.clips);
        expect(find.byKey(const Key('addchild-save')), findsNothing,
            reason: 'back from child home never reaches Add child (it would skip the parental gate)');
        expect(await s.store.list(), hasLength(1));
        await unmount(tester);
      });

      testWidgets('(b) screen 3 for a stored profile with ageNoteSeen true and under 1½: no note, '
          'only the band sentence, no live region, nothing announced', (tester) async {
        // The migrated v1 profile, already in the file with a stored true and
        // an under-1½ birthday.
        final f = FakeStoreFiles({progressFile: encodeJson(v1Doc(language: 'en'))});
        await openStore(f).list(); // migrates to v2 and writes it
        final doc = f.json(progressFile);
        final id = (doc['profiles'] as Map<String, dynamic>).keys.single;
        (doc['profiles'][id] as Map<String, dynamic>)
          ..['ageNoteSeen'] = true
          ..['birthday'] = {'y': liaBirthday.$3, 'm': liaBirthday.$2, 'd': liaBirthday.$1};
        expect(doc['profiles'][id]['needsDetails'], isTrue, reason: 'set-up: still waits for details');

        final s = await pumpAddChildFor(tester, doc);
        tester.takeAnnouncements();
        await fillAddChild(tester, s);
        expectNoNote(tester, en, where: 'stored true, under 1½');
        expect(anyTextMatches(tester, toddlerSentence(en, 'Lia')), isTrue,
            reason: 'the band sentence: ${allTexts(tester)}');
        expect(tester.takeAnnouncements(), isEmpty, reason: 'nothing is announced');

        await continueAddChild(tester, s);
        final lia = (await s.store.list()).single;
        expect(lia.id, id, reason: 'the same profile, not a second one');
        expect(stored(s, id)['ageNoteSeen'], isTrue);
        await unmount(tester);
      });
    });
  });

  group('10 · Edit: the under-1½ note', () {
    testWidgets('N3 on Edit: Save with under 1½ stores true; the next Edit shows no note',
        (tester) async {
      final s = await pumpParentArea(tester, [Kid('lia', 'rabbit', toddlerBirthday, nickname: 'Lia')]);
      await openEdit(tester, 'lia');
      expectNoNote(tester, en, where: 'Edit, 2 y 8 m');
      await pickBirthday(tester, liaBirthday.$1, liaBirthday.$2, liaBirthday.$3);
      expectNoteShown(tester, en, name: 'Lia', where: 'Edit, under 1½');
      expect(tester.getSemantics(find.byKey(const Key('profile-edit-save'))),
          isSemantics(isEnabled: true), reason: 'Save is never disabled by age');
      await saveEdit(tester, s);
      expect(stored(s, 'lia')['ageNoteSeen'], isTrue);
      expect(stored(s, 'lia')['birthday'], {'y': 2025, 'm': 6, 'd': 9});

      tester.takeAnnouncements();
      await openEdit(tester, 'lia');
      expectNoNote(tester, en, where: 'Edit again');
      expect(anyTextMatches(tester, toddlerSentence(en, 'Lia')), isTrue,
          reason: 'the band sentence: ${allTexts(tester)}');
      expect(tester.takeAnnouncements(), isEmpty);
      await unmount(tester);
    });

    testWidgets('N5: Edit, back without Save: the flag and the file are unchanged; the note shows '
        'again next time', (tester) async {
      final s = await pumpParentArea(tester, [Kid('lia', 'rabbit', toddlerBirthday, nickname: 'Lia')]);
      final before = List.of(s.files.files[progressFile]!);
      await openEdit(tester, 'lia');
      await pickBirthday(tester, liaBirthday.$1, liaBirthday.$2, liaBirthday.$3);
      expectNoteShown(tester, en, name: 'Lia', where: 'Edit, under 1½');
      await backFromEdit(tester, s);
      expect(s.files.files[progressFile], before, reason: 'leaving without saving writes nothing');
      expect((await s.store.list()).single.ageNoteSeen, isFalse);

      await openEdit(tester, 'lia');
      await pickBirthday(tester, liaBirthday.$1, liaBirthday.$2, liaBirthday.$3);
      expectNoteShown(tester, en, name: 'Lia', where: 'Edit again, still not seen');
      await unmount(tester);
    });

    testWidgets('N5: back without Save keeps a stored true', (tester) async {
      final s = await pumpParentArea(
          tester, [Kid('lia', 'rabbit', DateTime(2025, 6, 9), nickname: 'Lia')], seen: {'lia': true});
      await openEdit(tester, 'lia');
      expectNoNote(tester, en);
      await pickBirthdayPart(tester, 'year', olderBirthday.$3);
      await backFromEdit(tester, s);
      expect(stored(s, 'lia')['ageNoteSeen'], isTrue);
      expect(stored(s, 'lia')['birthday'], {'y': 2025, 'm': 6, 'd': 9});
      await unmount(tester);
    });

    testWidgets('N12 on screen: Save with 1½ or more never resets a stored true', (tester) async {
      final s = await pumpParentArea(
          tester, [Kid('lia', 'rabbit', DateTime(2025, 6, 9), nickname: 'Lia')], seen: {'lia': true});
      await openEdit(tester, 'lia');
      await pickBirthdayPart(tester, 'year', olderBirthday.$3);
      await saveEdit(tester, s);
      expect(stored(s, 'lia')['birthday'], {'y': 2024, 'm': 6, 'd': 9});
      expect(stored(s, 'lia')['ageNoteSeen'], isTrue);
      await openEdit(tester, 'lia');
      await pickBirthdayPart(tester, 'year', liaBirthday.$3);
      expectNoNote(tester, en, where: 'under 1½ again, already seen');
      await unmount(tester);
    });

    testWidgets('N6: each child has their own first note (Edit and Add a child)', (tester) async {
      final s = await pumpParentArea(tester, [
        Kid('ana', 'cat', DateTime(2025, 6, 9), nickname: 'Ana'),
        Kid('bia', 'fox', toddlerBirthday, nickname: 'Bia'),
      ], seen: {'ana': true});
      await openEdit(tester, 'ana');
      expectNoNote(tester, en, where: 'Ana has seen it');
      await backFromEdit(tester, s);

      await openEdit(tester, 'bia');
      await pickBirthday(tester, liaBirthday.$1, liaBirthday.$2, liaBirthday.$3);
      expectNoteShown(tester, en, name: 'Bia', where: 'Bia\'s first note');
      await saveEdit(tester, s);
      expect(stored(s, 'bia')['ageNoteSeen'], isTrue);
      expect(stored(s, 'ana')['ageNoteSeen'], isTrue);

      await tapKey(tester, 'pa-tab-profiles');
      await tapKey(tester, 'add-child');
      await quiet(tester, s.clips);
      expect(find.byKey(const Key('addchild-save')), findsOneWidget);
      await fillAddChild(tester, s, animal: 'owl', name: 'Caio');
      expectNoteShown(tester, en, name: 'Caio', where: 'a new third child');
      await continueAddChild(tester, s);
      final caio = (await s.store.list()).firstWhere((p) => p.nickname == 'Caio');
      expect(caio.ageNoteSeen, isTrue);
      await unmount(tester);
    });

    testWidgets('N8 on Edit: over 8: no note, only the band sentence', (tester) async {
      final s = await pumpParentArea(tester, [Kid('sam', 'rabbit', earlyBirthday, nickname: 'Sam')]);
      await openEdit(tester, 'sam');
      await pickBirthday(tester, 21, 1, 2017);
      expectNoNote(tester, en, where: '9 years');
      expect(anyTextMatches(tester, templatePattern(en['add.ageOther']!, {'name': 'Sam', 'age': 9})),
          isTrue, reason: 'the band sentence: ${allTexts(tester)}');
      await saveEdit(tester, s);
      expect(stored(s, 'sam')['ageNoteSeen'] ?? false, isFalse);
      await unmount(tester);
    });

    for (final lang in v6Languages) {
      testWidgets('N10 on Edit, $lang: a child without a nickname gets the no-name body',
          (tester) async {
        await pumpParentArea(tester, [Kid('anon', 'frog', toddlerBirthday)], parent: lang);
        await openEdit(tester, 'anon');
        await pickBirthday(tester, liaBirthday.$1, liaBirthday.$2, liaBirthday.$3);
        expectNoteShown(tester, strings[lang]!, name: null, where: '$lang, no name');
        await unmount(tester);
      });
    }
  });

  testWidgets('N9: Profiles list rows never show the note, whatever the flag', (tester) async {
    await pumpParentArea(tester, [
      Kid('seen', 'cat', DateTime(2025, 6, 9), nickname: 'Seen'),
      Kid('not', 'fox', DateTime(2025, 9, 1), nickname: 'Not'),
      Kid('old', 'owl', DateTime(2017, 10, 20), nickname: 'Old'),
    ], seen: {'seen': true});
    await tapKey(tester, 'pa-tab-profiles');
    for (final id in ['seen', 'not', 'old']) {
      final row = find.byKey(Key('profile-row-$id'));
      expect(row, findsOneWidget);
      expect(find.descendant(of: row, matching: noteFinder), findsNothing, reason: id);
    }
    expectNoNote(tester, en, where: 'Profiles list');
    await unmount(tester);
  });

  group('Sol (N1): with the note shown, every target stays at least 48', () {
    for (final e in v6Screens.entries) {
      for (final lang in v6Languages) {
        testWidgets('${e.key}, $lang: Add child and Edit with the note', (tester) async {
          final st = strings[lang]!;
          final s = await pumpAddChild(tester, size: e.value, lang: lang);
          await fillAddChild(tester, s);
          expectNoteShown(tester, st, name: 'Lia', where: 'Add child ($lang)');
          expectGrownUpTargets(tester, where: 'Add child with the note ($lang)');
          expect(shortSide(rectOf(tester, 'addchild-save')), greaterThanOrEqualTo(parentTarget - 0.01),
              reason: 'Continue');
          await unmount(tester);

          await pumpParentArea(tester, [Kid('lia', 'rabbit', toddlerBirthday, nickname: 'Lia')],
              parent: lang, size: e.value);
          await openEdit(tester, 'lia');
          await pickBirthday(tester, liaBirthday.$1, liaBirthday.$2, liaBirthday.$3);
          expectNoteShown(tester, st, name: 'Lia', where: 'Edit ($lang)');
          expectGrownUpTargets(tester, where: 'Edit with the note ($lang)');
          expect(shortSide(rectOf(tester, 'profile-edit-save')), greaterThanOrEqualTo(parentTarget - 0.01),
              reason: 'Save');
          await unmount(tester);
        });
      }
    }
  });

  group('the birthday year list', () {
    Finder year(int y) => find.byKey(Key('birthday-year-$y'));

    Future<void> openYears(WidgetTester tester) => tapKey(tester, 'birthday-year');

    testWidgets('Y1 on screen: 4 Dec 2026 starts at 2026, newest first, and ends at 1926',
        (tester) async {
      await pumpAddChild(tester);
      await openYears(tester);
      expect(year(2026), findsOneWidget);
      expect(year(2027), findsNothing, reason: 'no future year');
      expect(tester.getRect(year(2026)).top, lessThan(tester.getRect(year(2025)).top));
      expect(tester.getRect(year(2025)).top, lessThan(tester.getRect(year(2024)).top));

      final list = find.ancestor(of: year(2026), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(year(1926), 400, scrollable: list, maxScrolls: 200);
      expect(year(1926), findsOneWidget);
      await tester.drag(list, const Offset(0, -3000));
      await settle(tester);
      expect(year(1925), findsNothing, reason: '101 years: 2026 back to 1926');
      await unmount(tester);
    });

    testWidgets('Y1 on screen: 1 Jan 2027 starts at 2027', (tester) async {
      await pumpAddChild(tester, now: DateTime.utc(2027, 1, 1, 12));
      await openYears(tester);
      expect(year(2027), findsOneWidget);
      expect(year(2028), findsNothing);
      await unmount(tester);
    });

    testWidgets(y3PlainName, (tester) async {
      // A separate CI step runs it again with TZ=America/Sao_Paulo (the
      // command is in test/support/contract_v6.md).
      final at = DateTime(2026, 12, 31, 23, 30); // device local time
      if (Platform.environment[y3EnvFlag] == '1') {
        expect(at.timeZoneOffset, const Duration(hours: -3),
            reason: 'the time zone is really fixed to America/Sao_Paulo');
        expect(at.toUtc().year, 2027, reason: 'set-up: already 1 Jan in UTC');
      }
      await pumpAddChild(tester, now: at.toUtc());
      await openYears(tester);
      expect(year(2026), findsOneWidget);
      expect(year(2027), findsNothing, reason: 'the year comes from the local date');
      await unmount(tester);
    });

    testWidgets('Y2: Edit of a child whose stored year is older than the list keeps that year',
        (tester) async {
      final s = await pumpParentArea(
          tester, [Kid('gran', 'owl', DateTime(1920, 5, 3), nickname: 'Gran')]);
      await openEdit(tester, 'gran');
      final field = find.byKey(const Key('birthday-year'));
      expect(allTexts(tester, field).any((t) => t.contains('1920')), isTrue,
          reason: 'the stored year is the selected value: ${allTexts(tester, field)}');
      await saveEdit(tester, s);
      expect(stored(s, 'gran')['birthday'], {'y': 1920, 'm': 5, 'd': 3});
      await unmount(tester);
    });
  });
}
