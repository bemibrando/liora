import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/v6.dart';

/// Screens 10 Profiles, 11 Progress, 12 Settings (preview v6 notes "pa-*";
/// spec v6 §10–12; ADR-003 rev 2 §1, §4, §6; v7 addendum "Names in the
/// phone's Japanese font"). Account (13) is phase 2.
///
/// v8 (board-approved preview v8, LIO-77): the under-1½ note on Edit is in
/// age_note_test.dart; the Progress title is `progress.week` (P1 below). The
/// count rule itself is in test/play/play_rules_test.dart, unchanged.
const bundledFamilies = {'Baloo 2', 'Nunito', 'M PLUS Rounded 1c'};

void main() {
  final strings = {for (final l in v6Languages) l: v6Strings(l)};

  Future<Shell> pumpParentArea(WidgetTester tester, List<Kid> kids,
      {String parent = 'en', Size size = const Size(390, 844)}) async {
    final s = await pumpShell(tester, doc: v2Doc(kids, parentLanguage: parent), size: size);
    await openParentArea(tester, s, lang: parent);
    return s;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await settle(tester);
  }

  testWidgets('tabs: Profiles, Progress, Settings; no Account tab in phase 1', (tester) async {
    await pumpParentArea(tester, kidsOf(2));
    for (final t in ['profiles', 'progress', 'settings']) {
      expect(find.byKey(Key('pa-tab-$t')), findsOneWidget, reason: t);
    }
    expect(find.byKey(const Key('pa-tab-account')), findsNothing);
    await unmount(tester);
  });

  testWidgets('"Back to play" goes to the picker with several children, the home with one',
      (tester) async {
    final s = await pumpParentArea(tester, kidsOf(3));
    await tapKey(tester, 'pa-back-to-play');
    await quiet(tester, s.clips);
    expect(keysWithPrefix('picker-child-'), hasLength(3));
    await unmount(tester);

    final one = await pumpParentArea(tester, kidsOf(1));
    await tapKey(tester, 'pa-back-to-play');
    await quiet(tester, one.clips);
    expect(find.byKey(const Key('home-start-card')), findsOneWidget);
    await unmount(tester);
  });

  group('10 · Profiles', () {
    testWidgets('a row per child with the full birthday, the band and the play language',
        (tester) async {
      final kids = [
        Kid('bia', 'cat', DateTime(2024, 3, 14), nickname: 'Bia', playLanguage: 'pt-BR'),
        Kid('ken', 'bear', DateTime(2022, 8, 2), nickname: 'Ken', playLanguage: 'ja'),
        Kid('sam', 'rabbit', DateTime(2020, 1, 21), nickname: 'Sam', playLanguage: 'en'),
      ];
      await pumpParentArea(tester, kids);
      final en = strings['en']!;
      final want = {
        'bia': (en['band.toddler']!, en['lang.ptBR']!, '14', '2024'),
        'ken': (en['band.preschool']!, en['lang.ja']!, '2', '2022'),
        'sam': (en['band.early']!, en['lang.en']!, '21', '2020'),
      };
      for (final e in want.entries) {
        final row = find.byKey(Key('profile-row-${e.key}'));
        expect(row, findsOneWidget);
        final text = allTexts(tester, row).join(' | ');
        expect(text.contains(e.value.$1), isTrue, reason: '${e.key} band: $text');
        expect(text.contains(e.value.$2), isTrue, reason: '${e.key} language: $text');
        expect(RegExp('\\b${e.value.$3}\\b').hasMatch(text), isTrue, reason: '${e.key} day: $text');
        expect(text.contains(e.value.$4), isTrue, reason: '${e.key} year: $text');
        expect(find.byKey(Key('profile-edit-${e.key}')), findsOneWidget);
        expect(find.byKey(Key('profile-remove-${e.key}')), findsOneWidget);
      }
      expect(anyTextEquals(tester, fill(en['profiles.count']!, {'n': 3})), isTrue);
      await unmount(tester);
    });

    testWidgets('"Add a child" works below 10 and opens Add child', (tester) async {
      final s = await pumpParentArea(tester, kidsOf(9));
      expect(tester.getSemantics(find.byKey(const Key('add-child'))),
          isSemantics(isEnabled: true));
      await tapKey(tester, 'add-child');
      await quiet(tester, s.clips);
      expect(find.byKey(const Key('addchild-save')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('at 10 children "Add a child" is disabled and says why', (tester) async {
      final s = await pumpParentArea(tester, kidsOf(10));
      final en = strings['en']!;
      expect(tester.getSemantics(find.byKey(const Key('add-child'))),
          isSemantics(hasEnabledState: true, isEnabled: false));
      expect(anyTextEquals(tester, en['profiles.full']!), isTrue);
      expect(anyTextEquals(tester, fill(en['profiles.count']!, {'n': 10})), isTrue);
      await tapKey(tester, 'add-child');
      await quiet(tester, s.clips);
      expect(find.byKey(const Key('addchild-save')), findsNothing);
      expect(await s.store.list(), hasLength(10));
      await unmount(tester);
    });

    testWidgets('Edit shows "Edit {name}" and a Lesson field with Lesson 0 only',
        (tester) async {
      await pumpParentArea(tester, kidsOf(2));
      await tapKey(tester, 'profile-edit-kid1');
      final en = strings['en']!;
      expect(anyTextEquals(tester, fill(en['profiles.editTitle']!, {'name': 'Kid 1'})), isTrue);
      expect(anyTextEquals(tester, en['profiles.lesson']!), isTrue);
      expect(anyTextEquals(tester, en['add.lesson0']!), isTrue);
      expect(allTexts(tester).where((t) => RegExp(r'Lesson [1-9]').hasMatch(t)), isEmpty,
          reason: 'only Lesson 0 is offered');
      await unmount(tester);
    });

    testWidgets('Remove asks first; Cancel keeps the child', (tester) async {
      final s = await pumpParentArea(tester, kidsOf(3));
      await tapKey(tester, 'profile-remove-kid1');
      final en = strings['en']!;
      expect(find.byKey(const Key('remove-sheet')), findsOneWidget);
      expect(anyTextEquals(tester, fill(en['profiles.removeTitle']!, {'name': 'Kid 1'})), isTrue);
      final body = fill(en['profiles.removeBody']!, {'name': 'Kid 1'});
      expect(body.contains('progress and stickers'), isTrue, reason: 'the sheet says what goes');
      expect(anyTextEquals(tester, body), isTrue);
      await tapKey(tester, 'remove-cancel');
      expect(find.byKey(const Key('remove-sheet')), findsNothing);
      expect(await s.store.list(), hasLength(3));
      await unmount(tester);
    });

    testWidgets('confirming Remove deletes that child\'s progress and stickers, and only '
        'that child\'s', (tester) async {
      final at = v6Now.subtract(const Duration(days: 1));
      final kids = [
        Kid('keep', 'cat', earlyBirthday,
            nickname: 'Keep', events: [classCompleted('k'.padLeft(32, '0'), at)]),
        Kid('gone', 'fox', earlyBirthday,
            nickname: 'Gone', events: [classCompleted('g'.padLeft(32, '0'), at)]),
      ];
      final s = await pumpParentArea(tester, kids);
      await tapKey(tester, 'profile-remove-gone');
      await tapKey(tester, 'remove-confirm');
      await quiet(tester, s.clips);
      expect([for (final p in await s.store.list()) p.id], ['keep']);
      expect(find.byKey(const Key('profile-row-gone')), findsNothing);
      final file = utf8.decode(s.files.files[progressFile]!);
      expect(file.contains('g'.padLeft(32, '0')), isFalse, reason: 'its classes and stickers');
      expect(file.contains('Gone'), isFalse, reason: 'its nickname');
      expect(file.contains('k'.padLeft(32, '0')), isTrue, reason: 'the other child is untouched');
      await unmount(tester);
    });

    testWidgets('while the confirm sheet is open, focus stays inside it', (tester) async {
      await pumpParentArea(tester, kidsOf(3));
      await tapKey(tester, 'profile-remove-kid1');
      final sheet = rectOf(tester, 'remove-sheet');
      final outside = [
        for (final n in tester.semantics.simulatedAccessibilityTraversal())
          if (isActionable(n) && !sheet.inflate(1).contains(globalRect(n).center)) n,
      ];
      expect(outside, isEmpty, reason: 'actionable nodes outside the sheet: $outside');
      await unmount(tester);
    });
  });

  group('11 · Progress', () {
    List<Kid> three() => [
          Kid('none', 'cat', earlyBirthday, nickname: 'None'),
          Kid('met', 'bear', earlyBirthday,
              nickname: 'Met', events: [classCompleted('m'.padLeft(32, '0'), v6Now.subtract(const Duration(days: 1)))]),
          Kid('rest', 'owl', earlyBirthday,
              nickname: 'Rest', events: [classCompleted('r'.padLeft(32, '0'), v6Now.subtract(const Duration(minutes: 20)))]),
        ];

    testWidgets('a chip per child; before the first class, the empty state', (tester) async {
      await pumpParentArea(tester, three());
      await tapKey(tester, 'pa-tab-progress');
      for (final id in ['none', 'met', 'rest']) {
        expect(find.byKey(Key('progress-child-$id')), findsOneWidget);
      }
      await tapKey(tester, 'progress-child-none');
      final en = strings['en']!;
      expect(anyTextEquals(tester, fill(en['progress.emptyTitle']!, {'name': 'None'})), isTrue);
      expect(find.byKey(const Key('progress-status-L0')), findsNothing);
      await unmount(tester);
    });

    testWidgets('after 1 class: Lesson 0 "Met · class 1 of 2 done", with an icon, never '
        '"learned"', (tester) async {
      await pumpParentArea(tester, three());
      await tapKey(tester, 'pa-tab-progress');
      await tapKey(tester, 'progress-child-met');
      final en = strings['en']!;
      final tag = find.byKey(const Key('progress-status-L0'));
      expect(tag, findsOneWidget);
      final met = fill(en['progress.met']!, {'done': 1, 'total': 2});
      expect(allTexts(tester, tag).join(' ').contains(met), isTrue);
      expect(tester.getSemantics(tag).label.contains(met), isTrue,
          reason: 'the word is its screen-reader label');
      expect(find.descendant(of: tag, matching: find.byType(Icon)).evaluate().isNotEmpty ||
              find.descendant(of: tag, matching: find.byType(CustomPaint)).evaluate().isNotEmpty,
          isTrue, reason: 'never colour alone: an icon too');
      expect(anyTextEquals(tester, en['progress.lesson0']!), isTrue);
      final banned = RegExp(r'learn(ed|t)|master', caseSensitive: false);
      expect(allTexts(tester).where(banned.hasMatch), isEmpty);
      await unmount(tester);
    });

    for (final lang in v6Languages) {
      testWidgets('P1, $lang: the class count is titled with progress.week ("Classes in the last '
          '7 days"), never "this week"', (tester) async {
        await pumpParentArea(tester, three(), parent: lang);
        await tapKey(tester, 'pa-tab-progress');
        await tapKey(tester, 'progress-child-met');
        final st = strings[lang]!;
        expect(anyTextEquals(tester, st['progress.week']!), isTrue,
            reason: '$lang: ${allTexts(tester)}');
        expect(allTexts(tester).where((t) => RegExp('this week', caseSensitive: false).hasMatch(t)),
            isEmpty, reason: 'the v6 label is gone');
        await unmount(tester);
      });
    }

    testWidgets('a resting child shows "Next class in N min" in whole minutes', (tester) async {
      await pumpParentArea(tester, three());
      await tapKey(tester, 'pa-tab-progress');
      await tapKey(tester, 'progress-child-rest');
      final en = strings['en']!;
      expect(anyTextEquals(tester, fill(en['progress.next']!, {'min': 40})), isTrue,
          reason: 'class 20 min ago: 40 min left');
      await unmount(tester);
    });
  });

  group('12 · Settings', () {
    testWidgets('sound effects and music sliders save their value and report it',
        (tester) async {
      final s = await pumpParentArea(tester, kidsOf(1));
      await tapKey(tester, 'pa-tab-settings');
      for (final (key, field) in [('settings-sfx', 'sfxVolume'), ('settings-music', 'musicVolume')]) {
        final before = s.files.json(progressFile)['settings'][field] as num;
        final r = rectOf(tester, key);
        await tester.tapAt(Offset(r.left + r.width * 0.1, r.center.dy));
        await settle(tester);
        final after = s.files.json(progressFile)['settings'][field] as num;
        expect(after, lessThan(before), reason: '$key moved down and was saved');
        expect(tester.getSemantics(find.byKey(Key(key))).value, isNotEmpty,
            reason: 'sliders report their value');
      }
      await unmount(tester);
    });

    testWidgets('rest time is information only: "1 hour", fixed', (tester) async {
      await pumpParentArea(tester, kidsOf(1));
      await tapKey(tester, 'pa-tab-settings');
      final en = strings['en']!;
      expect(anyTextEquals(tester, en['settings.rest']!), isTrue);
      expect(anyTextEquals(tester, en['settings.restValue']!), isTrue);
      expect(find.byKey(const Key('settings-parent-lang')), findsOneWidget);
      await unmount(tester);
    });
  });

  group('48 pt targets, labels from the language files, focus order', () {
    for (final e in v6Screens.entries) {
      for (final lang in v6Languages) {
        testWidgets('${e.key}, $lang: every target on Profiles, Progress and Settings is at '
            'least 48', (tester) async {
          await pumpParentArea(tester, kidsOf(3), parent: lang, size: e.value);
          for (final tab in ['profiles', 'progress', 'settings']) {
            await tapKey(tester, 'pa-tab-$tab');
            expectGrownUpTargets(tester, where: '$tab ($lang)');
            final unlabelled = [for (final t in tapTargets(tester)) if (t.label.trim().isEmpty) t];
            expect(unlabelled, isEmpty, reason: '$tab: every control has a label');
          }
          await tapKey(tester, 'pa-tab-profiles');
          await tapKey(tester, 'profile-remove-kid0');
          expectGrownUpTargets(tester, where: 'remove sheet ($lang)');
          await unmount(tester);
        });
      }
    }

    testWidgets('labels come from the language files, not literals: they change with the '
        'parent-area language', (tester) async {
      const keys = ['pa-tab-profiles', 'pa-tab-progress', 'pa-tab-settings', 'pa-back-to-play',
        'add-child', 'profile-edit-kid0', 'profile-remove-kid0'];
      Future<Map<String, String>> labels(String lang) async {
        await pumpParentArea(tester, kidsOf(2), parent: lang);
        final out = {for (final k in keys) k: tester.getSemantics(find.byKey(Key(k))).label};
        await unmount(tester);
        return out;
      }

      final en = await labels('en');
      final ja = await labels('ja');
      final pt = await labels('pt-BR');
      for (final k in keys) {
        expect(en[k], isNotEmpty, reason: k);
        expect(ja[k], isNot(en[k]), reason: '$k: same label in EN and JA');
        expect(pt[k], isNot(en[k]), reason: '$k: same label in EN and pt-BR');
      }
    });

    testWidgets('focus order: the tabs come first', (tester) async {
      await pumpParentArea(tester, kidsOf(2));
      final tabs = [for (final t in ['profiles', 'progress', 'settings']) rectOf(tester, 'pa-tab-$t')];
      final order = [
        for (final n in tester.semantics.simulatedAccessibilityTraversal())
          if (isActionable(n)) globalRect(n),
      ];
      final tabIdx = [for (final t in tabs) order.indexWhere((r) => sameRect(r, t, eps: 2))];
      expect(tabIdx.every((i) => i >= 0), isTrue, reason: 'each tab is focusable');
      expect(tabIdx, [0, 1, 2], reason: 'tabs first, in order');
      await unmount(tester);
    });
  });

  group('JA nicknames: the whole name in the phone\'s font when a character is missing '
      'from the subset (v7 addendum; CTO accepted the fallback)', () {
    final jaChars = <int>{};
    for (final f in Directory('assets/i18n/ja').listSync().whereType<File>()) {
      if (f.path.endsWith('.json')) {
        for (final v in (jsonDecode(f.readAsStringSync()) as Map).values) {
          if (v is String) jaChars.addAll(v.runes);
        }
      }
    }
    final kana = (jaChars.where((c) => c >= 0x3041 && c <= 0x3093).toList()..sort());
    final covered = String.fromCharCodes(kana.take(2));
    const missing = 'ゆ龍'; // 龍 (U+9F8D) is not in any ja text

    test('set-up: the covered name is fully in the ja text, the other is not', () {
      expect(covered.runes.length, 2);
      expect(jaChars.contains(0x9F8D), isFalse);
    });

    Future<void> check(WidgetTester tester, String name, {required bool system}) async {
      final spans = nameSpans(tester, name);
      expect(spans, isNotEmpty, reason: '"$name" is drawn in one span somewhere');
      for (final s in spans) {
        if (system) {
          expect(s.families.intersection(bundledFamilies), isEmpty,
              reason: '"$name" must use the phone font for the whole name: ${s.families}');
        } else {
          expect(s.families.contains('M PLUS Rounded 1c'), isTrue,
              reason: '"$name" fully in the subset uses the bundled font: ${s.families}');
        }
      }
    }

    for (final (label, name, system) in [
      ('missing character', missing, true),
      ('fully covered', 'COVERED', false),
    ]) {
      testWidgets('$label: Profiles row, "Edit {name}" and "Remove {name}?"', (tester) async {
        final nick = name == 'COVERED' ? covered : name;
        await pumpParentArea(
            tester, [Kid('k', 'cat', earlyBirthday, nickname: nick, playLanguage: 'ja'), Kid('o', 'fox', earlyBirthday)],
            parent: 'ja');
        await check(tester, nick, system: system);
        await tapKey(tester, 'profile-edit-k');
        await check(tester, nick, system: system);
        await tapKey(tester, 'pa-tab-profiles');
        await tapKey(tester, 'profile-remove-k');
        await check(tester, nick, system: system);
        await unmount(tester);
      });
    }
  });
}

bool isActionable(SemanticsNode n) {
  final d = n.getSemanticsData();
  return d.hasAction(SemanticsAction.tap) ||
      d.hasAction(SemanticsAction.longPress) ||
      d.hasAction(SemanticsAction.increase);
}

Rect globalRect(SemanticsNode n) {
  var r = n.rect;
  SemanticsNode? cur = n;
  while (cur != null) {
    if (cur.transform != null) r = MatrixUtils.transformRect(cur.transform!, r);
    cur = cur.parent;
  }
  return r;
}

class NameSpan {
  NameSpan(this.text, this.families);
  final String text;
  final Set<String> families;
}

/// Leaf text spans that contain the whole [name], with their effective
/// font families (fontFamily + fontFamilyFallback, inherited).
List<NameSpan> nameSpans(WidgetTester tester, String name) {
  final out = <NameSpan>[];
  void visit(InlineSpan span, TextStyle inherited) {
    final style = inherited.merge(span.style);
    if (span is TextSpan) {
      final t = span.text ?? '';
      if (t.contains(name)) {
        out.add(NameSpan(t, {
          if (style.fontFamily != null) style.fontFamily!.split('/').last,
          ...?style.fontFamilyFallback,
        }));
      }
      for (final c in span.children ?? const <InlineSpan>[]) {
        visit(c, style);
      }
    }
  }

  for (final e in find.byType(RichText).evaluate()) {
    visit((e.widget as RichText).text, const TextStyle());
  }
  return out;
}
