import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/v6.dart';

/// LIO-65 item 6: every v6 key exists in pt-BR, EN and JA, and every child
/// voice line has a recorded clip in each language. Keys and clip ids are
/// from `screens-v6-content` on LIO-62 (Noa owns the text; these tests
/// enforce it).
///
/// v8 (board-approved preview v8, LIO-77): the Progress title `progress.week`
/// and the under-1½ age note keys `add.ageNote.title`, `add.ageNote.under` and
/// `add.ageNote.underNoName`, with `{name}` (key set confirmed by Mei on
/// LIO-88; the text moves into the files on LIO-95). The v7 over-8 note and
/// age line keys are gone.
const requiredKeys = <String, List<String>>{
  'voice.json': [
    'welcome.intro', 'welcome.say.ptBR', 'welcome.say.en', 'welcome.say.ja', 'welcome.offline',
    'picker.who', 'picker.tile', 'home.invite', 'home.start', 'home.rest', 'home.back',
    'gate.caption', 'animal.cat', 'animal.bear', 'animal.rabbit', 'animal.frog', 'animal.fox',
    'animal.owl', 'animal.sentence.cat', 'animal.sentence.bear', 'animal.sentence.rabbit',
    'animal.sentence.frog', 'animal.sentence.fox', 'animal.sentence.owl',
  ],
  'gate.json': [
    'gate.tag', 'gate.prompt', 'gate.wrong', 'gate.back', 'gate.del', 'gate.parentIcon',
    'gate.units.1', 'gate.units.2', 'gate.units.3', 'gate.units.4', 'gate.units.5',
    'gate.units.6', 'gate.units.7', 'gate.units.8', 'gate.units.9', 'gate.tens.2',
    'gate.tens.3', 'gate.tens.4', 'gate.tens.5', 'gate.tens.6', 'gate.tens.7', 'gate.tens.8',
    'gate.tens.9', 'gate.join',
  ],
  'screens.json': [
    'welcome.title', 'welcome.sub', 'welcome.choose', 'welcome.note', 'lang.ptBR', 'lang.en',
    'lang.ja', 'offline.tag', 'offline.title', 'offline.body', 'action.tryAgain', 'action.back',
    'action.continue', 'action.cancel', 'action.save', 'action.edit', 'action.remove',
    'signup.title', 'signup.sub', 'signup.email', 'signup.emailPh', 'signup.emailErr',
    'signup.password', 'signup.passwordPh', 'signup.privacyTitle', 'signup.privacyBody',
    'signup.privacyRead', 'signup.consent', 'signup.create', 'signup.have', 'signup.login',
    'add.title', 'add.sub', 'add.animalLabel', 'add.animalHelp', 'add.nickname',
    'add.nicknameOpt', 'add.nicknamePh', 'add.birthday', 'add.day', 'add.month', 'add.year',
    'add.ageOne', 'add.ageOther', 'add.bandNote.toddler', 'add.charTitle', 'add.charBody',
    'add.charEmpty', 'add.playLang', 'add.startLesson', 'add.lesson0', 'add.lessonFromBirthday',
    'add.lessonHelp', 'band.toddler', 'band.preschool', 'band.early', 'pack.tagDownloading',
    'pack.tagReady', 'pack.tagFailed', 'pack.titleDownloading', 'pack.titleReady',
    'pack.titleFailed', 'pack.body', 'pack.handOver', 'pack.bodyFailed', 'pack.done',
    'pack.progress', 'pack.startPlaying', 'home.rest.pill', 'pa.title', 'pa.tabProfiles',
    'pa.tabProgress', 'pa.tabSettings', 'pa.tabAccount', 'pa.backToPlay', 'profiles.title',
    'profiles.sub', 'profiles.row', 'profiles.add', 'profiles.count', 'profiles.full',
    'profiles.editTitle', 'profiles.animalFor', 'profiles.nickname', 'profiles.lesson',
    'profiles.lessonHelp', 'profiles.offlineNote', 'profiles.removeTitle', 'profiles.removeBody',
    'profiles.removeConfirm', 'progress.title', 'progress.emptyTitle', 'progress.emptyBody',
    'progress.lessons', 'progress.next', 'progress.lesson0', 'progress.met', 'progress.onlyL0',
    'progress.change', 'progress.calendar', 'progress.stickersOne', 'progress.stickersOther',
    'progress.week', 'add.ageNote.title', 'add.ageNote.under', 'add.ageNote.underNoName',
    'settings.title', 'settings.sub', 'settings.lang', 'settings.langHelp', 'settings.sfx',
    'settings.music', 'settings.rest', 'settings.restHelp', 'settings.restValue',
    'settings.motion', 'settings.motionHelp', 'account.title', 'account.email',
    'account.password', 'account.change', 'account.privacy', 'account.privacySub',
    'account.read', 'account.logout', 'account.logoutSub', 'account.logoutBtn', 'account.wipe',
    'account.wipeSub', 'account.delete', 'account.deleteSub', 'account.deleteBtn',
    'account.deleteTitle', 'account.deleteBody', 'account.deletePw', 'account.deleteAll',
  ],
};

/// Recorded child lines (LIO-62 §6): 17 clips per language (§6 says "15"
/// but its own table lists these 17; reported to Noa).
const childClips = [
  'welcome.intro', 'welcome.say.ptBR', 'welcome.say.en', 'welcome.say.ja', 'welcome.offline',
  'picker.who', 'animal.cat', 'animal.bear', 'animal.rabbit', 'animal.frog', 'animal.fox',
  'animal.owl', 'home.invite', 'home.start', 'home.rest', 'home.back', 'gate.caption',
];

void expectM4a(String path, List<String> problems) {
  final f = File(path);
  if (!f.existsSync()) {
    problems.add('missing $path');
    return;
  }
  final b = f.readAsBytesSync();
  if (b.length < 12 || ascii.decode(b.sublist(4, 8), allowInvalid: true) != 'ftyp') {
    problems.add('$path is not an .m4a file');
  }
}

void main() {
  group('keys in all three languages', () {
    for (final file in v6TextFiles) {
      test('$file exists in pt-BR, EN and JA with every required key', () {
        final problems = <String>[];
        for (final lang in v6Languages) {
          final path = 'assets/i18n/$lang/$file';
          if (!File(path).existsSync()) {
            problems.add('missing $path');
            continue;
          }
          final keys = readTextFile(lang, file).keys.toSet();
          for (final k in requiredKeys[file]!) {
            if (!keys.contains(k)) problems.add('$lang/$file: no "$k"');
          }
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });

      test('$file: same keys in every language, no empty text, same placeholders', () {
        final en = readTextFile('en', file);
        final problems = <String>[];
        for (final lang in v6Languages) {
          final m = readTextFile(lang, file);
          final missing = en.keys.toSet().difference(m.keys.toSet());
          final extra = m.keys.toSet().difference(en.keys.toSet());
          if (missing.isNotEmpty) problems.add('$lang/$file lacks $missing');
          if (extra.isNotEmpty) problems.add('$lang/$file has extra $extra');
          m.forEach((k, v) {
            if (v.trim().isEmpty) problems.add('$lang/$file "$k" is empty');
            if (en.containsKey(k)) {
              final want = placeholdersOf(en[k]!), got = placeholdersOf(v);
              if (got.length != want.length || !got.containsAll(want)) {
                problems.add('$lang/$file "$k": placeholders $got != $want');
              }
            }
          });
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }

    test('age note (LIO-88): only `under` names the child, and the v7 over-8 note and age '
        'line keys are gone', () {
      for (final lang in v6Languages) {
        final m = readTextFile(lang, 'screens.json');
        expect(placeholdersOf(m['add.ageNote.under'] ?? ''), {'name'}, reason: lang);
        expect(placeholdersOf(m['add.ageNote.underNoName'] ?? '{missing}'), isEmpty, reason: lang);
        expect(placeholdersOf(m['add.ageNote.title'] ?? '{missing}'), isEmpty, reason: lang);
        final stale = m.keys.where((k) =>
            (k.startsWith('add.ageNote.') &&
                !{'add.ageNote.title', 'add.ageNote.under', 'add.ageNote.underNoName'}.contains(k)) ||
            k.startsWith('ageNote.'));
        expect(stale, isEmpty, reason: '$lang: over-8 note, age line or old LIO-86 names');
      }
    });

    test('no v6 key is defined in two files of the same language', () {
      for (final lang in v6Languages) {
        final seen = <String, String>{};
        for (final file in v6TextFiles) {
          for (final k in readTextFile(lang, file).keys) {
            expect(seen.containsKey(k), isFalse, reason: '$lang: "$k" in ${seen[k]} and $file');
            seen[k] = file;
          }
        }
      }
    });

    test('"learned" and "mastered" are never used (met / practised only)', () {
      final banned = RegExp(r'\blearn(ed|t)\b|\bmaster(ed|y)\b', caseSensitive: false);
      final en = v6Strings('en');
      final hits = [for (final e in en.entries) if (banned.hasMatch(e.value)) e.key];
      expect(hits, isEmpty);
    });

    test('child voice lines have no failure words and no timers (EN source)', () {
      final voice = readTextFile('en', 'voice.json');
      final banned = RegExp(r'\b(wrong|error|fail\w*|hurry|seconds?|minutes?|timer)\b',
          caseSensitive: false);
      final hits = [for (final e in voice.entries) if (banned.hasMatch(e.value)) '${e.key}: ${e.value}'];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  });

  group('a recorded clip for each child line', () {
    for (final lang in v6Languages) {
      test('$lang: assets/audio/$lang/<clip id>.m4a for all ${childClips.length} lines', () {
        final problems = <String>[];
        for (final id in childClips) {
          expectM4a('assets/audio/$lang/$id.m4a', problems);
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }

    test('the sleepy sound (no words) is one language-free file', () {
      final problems = <String>[];
      expectM4a('assets/audio/sfx/sleepy.m4a', problems);
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('each language button says its own language: the same audio in all three', () {
      for (final id in ['welcome.say.ptBR', 'welcome.say.en', 'welcome.say.ja']) {
        final en = File('assets/audio/en/$id.m4a');
        expect(en.existsSync(), isTrue, reason: id);
        for (final lang in ['pt-BR', 'ja']) {
          final other = File('assets/audio/$lang/$id.m4a');
          expect(other.existsSync(), isTrue, reason: '$lang $id');
          expect(other.readAsBytesSync(), en.readAsBytesSync(), reason: '$lang $id');
        }
      }
    });

    test('every child voice key has a clip, except the composed picker.tile and the '
        'written animal.sentence.* forms', () {
      final spoken = readTextFile('en', 'voice.json').keys.where(
          (k) => k != 'picker.tile' && !k.startsWith('animal.sentence.'));
      expect(spoken.toSet(), childClips.toSet());
    });

    test('picker.tile is "{animal}" plus punctuation, so the animal clip says it', () {
      for (final lang in v6Languages) {
        final t = readTextFile(lang, 'voice.json')['picker.tile']!;
        expect(placeholdersOf(t), {'animal'}, reason: lang);
      }
    });
  });

  group('gate words (LIO-62 §4)', () {
    test('units and tens contain no digits, and the join has both parts', () {
      for (final lang in v6Languages) {
        final g = readTextFile(lang, 'gate.json');
        for (final e in g.entries) {
          if (e.key.startsWith('gate.units.') || e.key.startsWith('gate.tens.')) {
            expect(RegExp(r'[0-9０-９]').hasMatch(e.value), isFalse, reason: '$lang ${e.key}');
          }
        }
        expect(placeholdersOf(g['gate.join']!), {'tens', 'unit'}, reason: lang);
      }
    });

    test('every gate number reads differently (no two numbers share words)', () {
      for (final lang in v6Languages) {
        expect(gateNumbersByWords(lang), hasLength(72), reason: '$lang: 21–99 without 30…90');
      }
    });
  });
}
