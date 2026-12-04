import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Age band rule (CTO final table, LIO-64 #3; Nina/Eli LIO-71, Bea LIO-72):
/// age in completed months; under 3 → toddler; 3 to under 5 → preschool;
/// 5 and up → early; under 1.5 → toddler and over 8 → early (clamped).
/// Add child never blocks.
void main() {
  AgeBand band(int y, int m, int d, DateTime today) =>
      ageBandFor(FullDate(y, m, d), today);

  group('ageBandFor', () {
    final today = DateTime(2026, 12, 4);

    test('boundaries are counted in completed months', () {
      // 3 years old on 14 Mar 2026: 35 completed months the day before.
      expect(band(2023, 3, 14, DateTime(2026, 3, 13)), AgeBand.toddler);
      expect(band(2023, 3, 14, DateTime(2026, 3, 14)), AgeBand.preschool);
      // 5 years old on 2 Aug 2027.
      expect(band(2022, 8, 2, DateTime(2027, 8, 1)), AgeBand.preschool);
      expect(band(2022, 8, 2, DateTime(2027, 8, 2)), AgeBand.early);
    });

    test('the three bands in SCOPE §5.2', () {
      expect(band(2024, 3, 14, today), AgeBand.toddler); // 2 y 8 m
      expect(band(2022, 8, 2, today), AgeBand.preschool); // 4 y 4 m
      expect(band(2020, 1, 21, today), AgeBand.early); // 6 y 10 m
      expect(band(2018, 12, 5, today), AgeBand.early); // 7 y 11 m
    });

    // Board decision LIO-68 (D-2026-12-04-A/B): under 1½ is allowed and is
    // Toddler; over 8 is allowed, with no cap, and stays Early school. Clear
    // ages only: the exact "over 8" boundary is still open (CTO, 4 Dec).
    test('under 1.5 is clamped to toddler, over 8 to early (never blocked)', () {
      expect(band(2026, 6, 1, today), AgeBand.toddler); // 6 months
      expect(band(2025, 9, 1, today), AgeBand.toddler); // 1 y 3 m
      expect(band(2026, 12, 4, today), AgeBand.toddler); // born today
      expect(band(2015, 6, 1, today), AgeBand.early); // 11 y
      expect(band(2016, 6, 1, today), AgeBand.early); // 10 y
      expect(band(2014, 6, 1, today), AgeBand.early); // 12 y
    });

    test('clear ages 1, 10 and 12 on any day of the year', () {
      for (var m = 1; m <= 12; m++) {
        final t = DateTime(2026, m, 15);
        expect(band(t.year - 1, m, 1, t), AgeBand.toddler, reason: 'age 1 on $t');
        expect(band(t.year - 10, m, 1, t), AgeBand.early, reason: 'age 10 on $t');
        expect(band(t.year - 12, m, 1, t), AgeBand.early, reason: 'age 12 on $t');
      }
    });

    test('it is recalculated from the birthday: the same child moves up', () {
      final b = FullDate(2023, 6, 10);
      expect(ageBandFor(b, DateTime(2026, 6, 9)), AgeBand.toddler);
      expect(ageBandFor(b, DateTime(2026, 6, 10)), AgeBand.preschool);
      expect(ageBandFor(b, DateTime(2028, 6, 10)), AgeBand.early);
    });
  });

  group('minTap: Liora band minimums (fixed numbers, LIO-41)', () {
    test('112 / 88 / 64, never the generic 44', () {
      expect(minTap(AgeBand.toddler), tapToddler);
      expect(minTap(AgeBand.preschool), tapPreschool);
      expect(minTap(AgeBand.early), tapEarly);
      for (final b in AgeBand.values) {
        expect(minTap(b), greaterThan(44));
      }
    });
  });

  group('sharedBand: the youngest live child decides (ADR-003 §6)', () {
    test('youngest child wins, and a needsDetails profile is ignored', () async {
      final files = FakeStoreFiles({
        progressFile: encodeJson(v2Doc([
          Kid('a', 'cat', earlyBirthday),
          Kid('b', 'bear', preschoolBirthday),
        ])),
      });
      final store = openStore(files);
      final live = await store.list();
      expect(sharedBand(live, v6Now), AgeBand.preschool);

      await store.add(NewChild(
          animal: Animal.fox, birthday: FullDate(2024, 3, 14), playLanguage: 'en'));
      expect(sharedBand(await store.list(), v6Now), AgeBand.toddler);
    });

    test('a migrated profile waiting for details does not count', () async {
      final files = FakeStoreFiles({progressFile: encodeJson(v1Doc())});
      final store = openStore(files);
      expect(await store.list(), isEmpty, reason: 'needsDetails profiles are hidden');
      await store.add(NewChild(animal: Animal.owl, birthday: FullDate(2020, 1, 21), playLanguage: 'en'));
      expect(sharedBand(await store.list(), v6Now), AgeBand.early);
    });
  });
}
