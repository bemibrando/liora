import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v8.dart';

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

    // The screen gets "now" from the clock and must take the year from the
    // device's local date. The check runs again in a separate `flutter test`
    // with the time zone fixed to America/Sao_Paulo (UTC−3, no daylight time
    // since 2019): there, 31 Dec 23:30 local is already 1 Jan in UTC, so a
    // list built from the UTC year would start at 2027.
    test('Add child year list at 31 Dec 23:30 in America/Sao_Paulo starts at 2026', () async {
      final root = Platform.environment['FLUTTER_ROOT'];
      final flutter = root == null ? 'flutter' : '$root/bin/flutter';
      final r = await Process.run(
        flutter,
        ['test', 'test/screens/age_note_test.dart', '--plain-name', y3PlainName],
        environment: {'TZ': 'America/Sao_Paulo', y3EnvFlag: '1'},
      );
      expect(r.exitCode, 0, reason: 'TZ=America/Sao_Paulo run failed:\n${r.stdout}\n${r.stderr}');
      expect('${r.stdout}', contains('All tests passed'),
          reason: 'the Y3 screen test really ran:\n${r.stdout}');
    }, timeout: const Timeout(Duration(minutes: 10)));
  });
}
