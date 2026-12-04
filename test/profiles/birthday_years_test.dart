import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';

/// v8 birthday year list (`v8-design` §3 on LIO-85; board answer on LIO-77:
/// the current year back 100 years, computed every time, no constant year).
/// Y3 (CTO, LIO-91): it uses the device's local date.
void main() {
  group('Y1: birthdayYears(today)', () {
    test('4 Dec 2026: 2026 down to 1926, 101 entries, newest first', () {
      final ys = birthdayYears(DateTime(2026, 12, 4));
      expect(ys, hasLength(101));
      expect(ys.first, 2026);
      expect(ys.last, 1926);
      expect(ys, [for (var y = 2026; y >= 1926; y--) y]);
    });

    test('1 Jan 2027: starts at 2027 and ends at 1927 (it moves with the date)', () {
      final ys = birthdayYears(DateTime(2027, 1, 1));
      expect(ys, hasLength(101));
      expect(ys.first, 2027);
      expect(ys.last, 1927);
      expect(ys, [for (var y = 2027; y >= 1927; y--) y]);
    });

    test('no constant year: any year gives year … year − 100', () {
      for (final y in [2026, 2030, 2041, 2100]) {
        final ys = birthdayYears(DateTime(y, 6, 15));
        expect(ys.first, y);
        expect(ys.last, y - 100);
        expect(ys.toSet(), hasLength(101), reason: 'no repeats');
      }
    });

    test('it is a range limit, not an age rule: every year in it is a valid birthday', () {
      final today = DateTime(2026, 12, 4);
      for (final y in birthdayYears(today)) {
        final b = FullDate(y, 1, 1);
        expect(AgeBand.values, contains(ageBandFor(b, today)), reason: '$y');
      }
    });
  });

  group('Y3: the device\'s local date', () {
    test('31 Dec 23:30 local: the list still starts at that year', () {
      expect(birthdayYears(DateTime(2026, 12, 31, 23, 30)).first, 2026);
      expect(birthdayYears(DateTime(2026, 12, 31, 23, 59, 59)).first, 2026);
      expect(birthdayYears(DateTime(2027, 1, 1)).first, 2027);
    });
  });
  // The screen check (y3PlainName in test/screens/age_note_test.dart) runs
  // again in a separate CI step with TZ=America/Sao_Paulo (UTC−3, no daylight
  // time since 2019), where 31 Dec 23:30 local is already 1 Jan in UTC. The
  // command is in test/support/contract_v6.md.
}
