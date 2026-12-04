import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Parental gate step 2 (board's choice on v4; ADR-003 §3; LIO-62 §4):
/// type a number written in words in the parent-area language. A wrong
/// answer gives a new number. No lockout, no counter, no timer.
void main() {
  final read = mapReader(preloadJsonAssets());

  group('GateWords (range and words from assets/i18n/<lang>/gate.json)', () {
    for (final lang in v6Languages) {
      test('$lang: 21 to 99, words built from the language file', () async {
        final w = await GateWords.load(lang, read);
        expect(w.min, 21);
        expect(w.max, 99);
        final expected = gateNumbersByWords(lang).map((words, n) => MapEntry(n, words));
        for (final e in expected.entries) {
          expect(w.wordsFor(e.key), e.value, reason: '$lang ${e.key}');
        }
      });
    }

    test('examples from screens-v6-content', () async {
      final en = await GateWords.load('en', read);
      final pt = await GateWords.load('pt-BR', read);
      final ja = await GateWords.load('ja', read);
      expect(en.wordsFor(47), 'forty-seven');
      expect(pt.wordsFor(47), 'quarenta e sete');
      expect(ja.wordsFor(47), '四十七');
      expect(en.wordsFor(21), 'twenty-one');
      expect(pt.wordsFor(21), 'vinte e um');
      expect(ja.wordsFor(62), '六十二');
    });

    test('the words never contain digits (the number is not given away)', () async {
      for (final lang in v6Languages) {
        final w = await GateWords.load(lang, read);
        for (var n = 21; n <= 99; n++) {
          if (n % 10 == 0) continue;
          expect(RegExp(r'[0-9０-９]').hasMatch(w.wordsFor(n)), isFalse, reason: '$lang $n');
        }
      }
    });
  });

  group('GateChallenge', () {
    late GateWords words;
    setUpAll(() async => words = await GateWords.load('en', read));

    test('two digit slots; the number is in range, never a round ten, '
        'and its words match', () {
      final seen = <int>{};
      for (var seed = 0; seed < 300; seed++) {
        final g = GateChallenge(words, Random(seed));
        expect(g.slots, 2);
        expect(g.number, inInclusiveRange(21, 99));
        expect(g.number % 10, isNot(0));
        expect(g.words, words.wordsFor(g.number));
        expect(g.entered, '');
        seen.add(g.number);
      }
      expect(seen.length, greaterThan(30), reason: 'numbers really vary');
    });

    test('the right digits open it', () {
      final g = GateChallenge(words, Random(1));
      final digits = '${g.number}'.split('').map(int.parse).toList();
      expect(g.type(digits[0]), GateOutcome.pending);
      expect(g.entered, '${digits[0]}');
      expect(g.type(digits[1]), GateOutcome.opened);
    });

    test('delete removes the last digit', () {
      final g = GateChallenge(words, Random(2));
      final digits = '${g.number}'.split('').map(int.parse).toList();
      g.type(digits[0]);
      g.delete();
      expect(g.entered, '');
      g.delete(); // nothing to delete: still fine
      expect(g.entered, '');
      expect(g.type(digits[0]), GateOutcome.pending);
      expect(g.type(digits[1]), GateOutcome.opened);
    });

    test('a wrong answer gives a new number, never the same twice in a row', () {
      final g = GateChallenge(words, Random(3));
      for (var i = 0; i < 200; i++) {
        final before = g.number;
        final wrong = before == 99 ? 98 : before + 1;
        final d = '$wrong'.split('').map(int.parse).toList();
        expect(g.type(d[0]), GateOutcome.pending);
        expect(g.type(d[1]), GateOutcome.newNumber);
        expect(g.number, isNot(before));
        expect(g.entered, '');
        expect(g.words, words.wordsFor(g.number));
      }
    });

    test('no lockout: after 1000 wrong answers the right one still opens at once', () {
      final g = GateChallenge(words, Random(4));
      for (var i = 0; i < 1000; i++) {
        final wrong = g.number == 21 ? 22 : 21;
        g.type(wrong ~/ 10);
        g.type(wrong % 10);
      }
      final d = '${g.number}'.split('').map(int.parse).toList();
      g.type(d[0]);
      expect(g.type(d[1]), GateOutcome.opened);
    });
  });
}
