import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';

/// v8 under-1½ note, pure rules (`v8-design` §1 on LIO-85, CTO-approved on
/// LIO-89; board-approved preview v8, LIO-77, "once per child").
/// Under 1½ = fewer than 18 completed months, counted like ageBandFor.
/// The note shows only while the child's flag is false; Continue or Save with
/// an under-1½ birthday sets it, and nothing ever sets it back to false.
void main() {
  final today = DateTime(2026, 12, 4);
  FullDate d(int y, int m, int day) => FullDate(y, m, day);

  group('isUnderOneAndHalf: fewer than 18 completed months', () {
    test('N7: exactly 18 completed months is 1½ (false); 17 is under (true)', () {
      expect(isUnderOneAndHalf(d(2025, 6, 4), today), isFalse, reason: '18 months today');
      expect(isUnderOneAndHalf(d(2025, 6, 5), today), isTrue, reason: '17 months, 18 tomorrow');
      expect(isUnderOneAndHalf(d(2025, 5, 4), today), isFalse, reason: '19 months');
      expect(isUnderOneAndHalf(d(2025, 7, 4), today), isTrue, reason: '17 months');
    });

    test('N7: the same child crosses 1½ on the day it has 18 completed months', () {
      final b = d(2025, 6, 9); // the preview's Lia
      expect(isUnderOneAndHalf(b, DateTime(2026, 12, 8)), isTrue);
      expect(isUnderOneAndHalf(b, DateTime(2026, 12, 9)), isFalse);
    });

    test('every birthday on days 1–28, every day of a year: completed months < 18', () {
      // Days 1–28 exist in every month, so "completed months" has one meaning.
      // (Birthdays on the 29th–31st follow ageBandFor's counting; the spec
      // gives no separate rule, so no expectation is written for them here.)
      int completedMonths(FullDate b, DateTime t) {
        var m = (t.year - b.year) * 12 + (t.month - b.month);
        if (t.day < b.day) m--;
        return m;
      }

      final problems = <String>[];
      for (var t = DateTime(2026, 1, 1); t.year == 2026; t = DateTime(t.year, t.month, t.day + 1)) {
        for (final (y, m) in [(2024, 7), (2024, 12), (2025, 1), (2025, 6), (2025, 8)]) {
          for (final day in [1, 14, 28]) {
            final b = d(y, m, day);
            if (DateTime(y, m, day).isAfter(t)) continue;
            final want = completedMonths(b, t) < 18;
            if (isUnderOneAndHalf(b, t) != want) problems.add('$y-$m-$day on $t: want $want');
          }
        }
      }
      expect(problems, isEmpty, reason: problems.take(10).join('\n'));
    });

    test('born today and a few months old are under 1½; under 1½ is always Toddler', () {
      for (final b in [d(2026, 12, 4), d(2026, 6, 1), d(2025, 9, 1), d(2025, 6, 5)]) {
        expect(isUnderOneAndHalf(b, today), isTrue, reason: '$b');
        expect(ageBandFor(b, today), AgeBand.toddler, reason: '$b');
      }
    });

    test('N8: over 8 is not under 1½ and there is no other age rule for the note', () {
      for (final b in [d(2017, 10, 20), d(2016, 6, 1), d(2014, 6, 1), d(1926, 1, 1)]) {
        expect(isUnderOneAndHalf(b, today), isFalse, reason: '$b');
        expect(ageBandFor(b, today), AgeBand.early, reason: '$b');
        expect(showAgeNote(entered: b, ageNoteSeen: false, today: today), isFalse, reason: '$b');
      }
    });
  });

  group('showAgeNote = a birthday is entered && !ageNoteSeen && under 1½', () {
    final under = d(2025, 6, 9);
    final older = d(2024, 3, 14);

    test('N1: under 1½ and not seen: shown', () {
      expect(showAgeNote(entered: under, ageNoteSeen: false, today: today), isTrue);
    });

    test('N2: 1½ or more: not shown, even when not seen', () {
      expect(showAgeNote(entered: older, ageNoteSeen: false, today: today), isFalse);
      expect(showAgeNote(entered: d(2025, 6, 4), ageNoteSeen: false, today: today), isFalse);
    });

    test('no birthday entered yet: not shown', () {
      expect(showAgeNote(entered: null, ageNoteSeen: false, today: today), isFalse);
    });

    test('N3/N13: already seen (stored true): never shown again', () {
      expect(showAgeNote(entered: under, ageNoteSeen: true, today: today), isFalse);
      expect(showAgeNote(entered: d(2026, 12, 4), ageNoteSeen: true, today: today), isFalse);
    });

    test('the same birthday stops showing the note once the child reaches 1½', () {
      expect(showAgeNote(entered: under, ageNoteSeen: false, today: DateTime(2026, 12, 9)), isFalse);
    });
  });

  group('ageNoteSeenAfterSave = before || under 1½ (written on Continue or Save)', () {
    test('N3: Continue or Save with under 1½ sets the flag', () {
      expect(ageNoteSeenAfterSave(before: false, saved: d(2025, 6, 9), today: today), isTrue);
    });

    test('N4: Continue or Save with 1½ or more leaves a false flag false', () {
      expect(ageNoteSeenAfterSave(before: false, saved: d(2024, 3, 14), today: today), isFalse);
      expect(ageNoteSeenAfterSave(before: false, saved: d(2025, 6, 4), today: today), isFalse,
          reason: 'exactly 18 months');
      expect(ageNoteSeenAfterSave(before: false, saved: d(2017, 10, 20), today: today), isFalse,
          reason: 'over 8 has no note, so nothing is seen');
    });

    test('N12: true is never set back to false, whatever birthday is saved', () {
      for (final b in [d(2025, 6, 9), d(2025, 6, 4), d(2024, 3, 14), d(2017, 10, 20)]) {
        expect(ageNoteSeenAfterSave(before: true, saved: b, today: today), isTrue, reason: '$b');
      }
    });
  });
}
