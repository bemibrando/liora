import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Child play rules behind screens 6 and 11 (ADR-003 rev 2 §4; CTO final
/// table #4 and #5; LIO-71, LIO-72, LIO-68):
/// - met = at least 1 class of the level, practised = every class it needs
///   (2 for L0), never "learned";
/// - rest = 1 hour after that child's last class, derived from its events;
/// - the class count is a rolling last 7 days in calendar days: today plus the
///   6 days before, by the device's local date, counted by finish time (Eli on
///   LIO-84 and LIO-87, relayed by Nina on LIO-83). A finish time in the future
///   (clock set back) counts as today: the window starts at today − 6 days,
///   00:00 local, and has no upper bound (Eli on LIO-84, 18:27 UTC; E8).
void main() {
  var n = 0;
  String eid() => (n++).toRadixString(16).padLeft(32, 'e');

  Future<(StoreChildPlay, FakeClock)> playWith(Map<String, List<DateTime>> classes,
      {DateTime? now}) async {
    final kids = [
      for (final e in classes.entries)
        Kid(e.key, 'cat', earlyBirthday,
            nickname: e.key, events: [for (final at in e.value) classCompleted(eid(), at)]),
    ];
    final f = FakeStoreFiles({progressFile: encodeJson(v2Doc(kids))});
    final clock = FakeClock(now ?? v6Now);
    final store = openStore(f, now: clock.now());
    return (StoreChildPlay(store, clock: clock), clock);
  }

  group('progressStatusFor: the only place the rule lives', () {
    test('L0 needs 2 classes', () {
      expect(progressStatusFor(0, 2), ProgressStatus.notStarted);
      expect(progressStatusFor(1, 2), ProgressStatus.met);
      expect(progressStatusFor(2, 2), ProgressStatus.practised);
      expect(progressStatusFor(3, 2), ProgressStatus.practised);
    });

    test('there is no "learned" or "mastered" status', () {
      expect(ProgressStatus.values.map((s) => s.name).toSet(),
          {'notStarted', 'met', 'practised'});
    });
  });

  group('minutesLeft: whole minutes, rounded up, never below 1', () {
    test('examples', () {
      final now = v6Now;
      expect(minutesLeft(now.add(const Duration(minutes: 60)), now), 60);
      expect(minutesLeft(now.add(const Duration(minutes: 59, seconds: 1)), now), 60);
      expect(minutesLeft(now.add(const Duration(minutes: 58)), now), 58);
      expect(minutesLeft(now.add(const Duration(seconds: 30)), now), 1);
      expect(minutesLeft(now.add(const Duration(seconds: 1)), now), 1);
    });
  });

  group('rest: 1 hour after that child\'s last class', () {
    test('no class yet: ready', () async {
      final (play, _) = await playWith({'a': []});
      expect(await play.homeState('a'), isA<Ready>());
    });

    test('a class 10 minutes ago: resting until one hour after it', () async {
      final at = v6Now.subtract(const Duration(minutes: 10));
      final (play, _) = await playWith({'a': [at]});
      final s = await play.homeState('a');
      expect(s, isA<Resting>());
      expect((s as Resting).until.toUtc(), at.add(const Duration(hours: 1)).toUtc());
    });

    test('the rest ends by itself: 59 min resting, 61 min ready', () async {
      final at = v6Now;
      final (play, clock) = await playWith({'a': [at]});
      clock.advance(const Duration(minutes: 59));
      expect(await play.homeState('a'), isA<Resting>());
      clock.advance(const Duration(minutes: 2));
      expect(await play.homeState('a'), isA<Ready>());
    });

    test('only the last class counts, and only that child\'s', () async {
      final (play, _) = await playWith({
        'a': [v6Now.subtract(const Duration(hours: 5)), v6Now.subtract(const Duration(minutes: 5))],
        'b': [v6Now.subtract(const Duration(hours: 2))],
        'c': [],
      });
      expect(await play.homeState('a'), isA<Resting>());
      expect(await play.homeState('b'), isA<Ready>());
      expect(await play.homeState('c'), isA<Ready>());
    });

    test('a clock set back never makes the rest longer than 1 hour', () async {
      final at = v6Now;
      final (play, clock) = await playWith({'a': [at]});
      clock.advance(const Duration(hours: -3)); // the phone's clock went back
      final s = await play.homeState('a');
      // Both Ready and Resting are allowed here; the rule is only that a
      // rest, if shown, is never longer than 1 hour.
      if (s is Resting) {
        expect(s.until.difference(clock.now()), lessThanOrEqualTo(const Duration(hours: 1)));
        expect(minutesLeft(s.until, clock.now()), lessThanOrEqualTo(60));
      }
    });
  });

  group('progress per child (screen 11)', () {
    test('L0: neutral before the first class, met after 1, practised after 2', () async {
      final (play, _) = await playWith({
        'none': [],
        'one': [v6Now.subtract(const Duration(days: 1))],
        'two': [v6Now.subtract(const Duration(days: 2)), v6Now.subtract(const Duration(days: 1))],
      });
      final none = await play.progress('none');
      expect(none.lessonId, 'L0');
      expect(none.classesNeeded, 2);
      expect(none.classesDone, 0);
      expect(none.status, ProgressStatus.notStarted);

      final one = await play.progress('one');
      expect(one.classesDone, 1);
      expect(one.status, ProgressStatus.met);

      final two = await play.progress('two');
      expect(two.classesDone, 2);
      expect(two.status, ProgressStatus.practised);
    });
  });

  group('stickers per child', () {
    test('a class gives that child a sticker on that day, and no one else', () async {
      final (play, _) = await playWith({
        'a': [DateTime(2026, 12, 2, 12), DateTime(2026, 11, 28, 12)],
        'b': [],
      });
      expect((await play.stickers('a', 2026, 12)).days, {2});
      expect((await play.stickers('a', 2026, 11)).days, {28});
      expect((await play.stickers('b', 2026, 12)).days, isEmpty);
    });
  });

  group('classes in the last 7 days (rolling, device local time)', () {
    // Midday times and whole days; the edge cases are in the next group.
    DateTime local(int y, int m, int d, [int h = 12]) => DateTime(y, m, d, h);

    test('a class today is counted', () async {
      final (play, _) = await playWith({'a': [local(2026, 12, 4, 9)]}, now: local(2026, 12, 4, 15));
      expect(await play.classesThisWeek('a'), 1);
    });

    test('no reset on a Monday (classes on the Saturday and Sunday before still count)',
        () async {
      final monday = local(2026, 12, 7, 15);
      expect(monday.weekday, DateTime.monday);
      final (play, _) = await playWith(
          {'a': [local(2026, 12, 5), local(2026, 12, 6), local(2026, 12, 7, 9)]}, now: monday);
      expect(await play.classesThisWeek('a'), 3);
    });

    test('no reset on a Sunday (classes on the Friday and Saturday before still count)',
        () async {
      final sunday = local(2026, 12, 6, 15);
      expect(sunday.weekday, DateTime.sunday);
      final (play, _) = await playWith(
          {'a': [local(2026, 12, 4), local(2026, 12, 5), local(2026, 12, 6, 9)]}, now: sunday);
      expect(await play.classesThisWeek('a'), 3);
    });

    test('classes long ago are not counted; other children are not counted', () async {
      final (play, _) = await playWith({
        'a': [local(2026, 11, 1), local(2026, 11, 20), local(2026, 12, 3)],
        'b': [local(2026, 12, 3), local(2026, 12, 4, 9)],
      }, now: local(2026, 12, 4, 15));
      expect(await play.classesThisWeek('a'), 1);
      expect(await play.classesThisWeek('b'), 2);
    });

    test('the count only uses the rolling rule (no Sunday or Monday option)', () {
      expect(WeekStart.values, [WeekStart.last7Days]);
    });
  });

  group('last 7 days: the calendar-day edge (Eli, LIO-84/LIO-87)', () {
    // Viewing day: Friday 4 Dec 2026 (device local time). Day −6 is Saturday
    // 28 Nov, day −7 is Friday 27 Nov. The `at` of a classCompleted event is
    // its finish time, saved in UTC.
    DateTime local(int d, int h, [int m = 0, int s = 0]) =>
        d >= 1 ? DateTime(2026, 12, d, h, m, s) : DateTime(2026, 11, 30 + d, h, m, s);
    final viewing = local(4, 15);

    Future<int> countAt(List<DateTime> classes, DateTime now) async {
      final (play, _) = await playWith({'a': classes}, now: now);
      return play.classesThisWeek('a');
    }

    test('E1: a class at 00:00 and at 00:05 on day −6 is counted', () async {
      expect(await countAt([local(-2, 0, 0)], viewing), 1, reason: '28 Nov 00:00');
      expect(await countAt([local(-2, 0, 5)], viewing), 1, reason: '28 Nov 00:05');
    });

    test('E2: a class at 23:55 and at 23:59:59 on day −7 is not counted '
        '(7×24 h back would still count it)', () async {
      expect(await countAt([local(-3, 23, 55)], viewing), 0, reason: '27 Nov 23:55');
      expect(await countAt([local(-3, 23, 59, 59)], viewing), 0, reason: '27 Nov 23:59:59');
    });

    test('E3: today and the 6 days before all count: one class a day for 8 days gives 7',
        () async {
      final days = [for (var d = -3; d <= 4; d++) local(d, 12)]; // 27 Nov .. 4 Dec
      expect(days.length, 8);
      expect(await countAt(days, viewing), 7);
    });

    test('E4: the number changes only at local midnight, never during the day', () async {
      // A class on day −6 at 08:00. Early and late on the viewing day it
      // counts; 7×24 h back from 23:59 would already have dropped it.
      final c = [local(-2, 8)];
      expect(await countAt(c, local(4, 0, 0)), 1, reason: '4 Dec 00:00');
      expect(await countAt(c, local(4, 7, 59)), 1, reason: '4 Dec 07:59');
      expect(await countAt(c, local(4, 23, 59)), 1, reason: '4 Dec 23:59');
      expect(await countAt(c, local(5, 0, 0)), 0, reason: '5 Dec 00:00: now day −7');
      expect(await countAt(c, local(5, 0, 5)), 0, reason: '5 Dec 00:05');
    });

    test('E5: recomputed when viewed, never a stored count: the same store drops the class '
        'when the clock passes midnight, and reading the count writes nothing', () async {
      final f = FakeStoreFiles({
        progressFile: encodeJson(v2Doc([
          Kid('a', 'cat', earlyBirthday, nickname: 'a', events: [classCompleted(eid(), local(-2, 8))]),
        ])),
      });
      final clock = FakeClock(local(4, 23, 59));
      final play = StoreChildPlay(openStore(f, now: clock.now()), clock: clock);
      expect(await play.classesThisWeek('a'), 1);
      f.log.clear(); // any first-open migration write is not about the count
      expect(await play.classesThisWeek('a'), 1);
      clock.advance(const Duration(minutes: 1)); // 5 Dec 00:00
      expect(await play.classesThisWeek('a'), 0);
      clock.advance(const Duration(minutes: 5)); // 5 Dec 00:05
      expect(await play.classesThisWeek('a'), 0);
      expect(f.log.where((e) => e.$1 == FileOp.writeAtomic), isEmpty,
          reason: 'no pre-computed count is saved');
    });

    test('E6: a class that crosses the boundary counts by its finish time', () async {
      // Started 23:50 on day −7, finished 00:10 on day −6: only the finish is
      // saved (`at`), and it is inside the window.
      expect(await countAt([local(-2, 0, 10)], viewing), 1);
      // Started inside the window but not finished: no classCompleted event,
      // so nothing to count (the empty case is E7).
    });

    test('E7: a child with no class in the last 7 days gets 0, not an error or null', () async {
      expect(await countAt([local(-10, 12)], viewing), 0);
      expect(await countAt([], viewing), 0);
    });

    test('E8: a class with a finish time in the future (clock set back) counts as today; '
        'the window has no upper bound', () async {
      // Eli's example (LIO-84, 18:27 UTC): a class finished on 5 Dec at 10:00,
      // then the clock goes back a day. On 4 Dec that class is "tomorrow", and
      // the 7-day count is 1.
      final f = FakeStoreFiles({
        progressFile: encodeJson(v2Doc([
          Kid('a', 'cat', earlyBirthday, nickname: 'a', events: [classCompleted(eid(), local(5, 10))]),
        ])),
      });
      final clock = FakeClock(local(5, 15));
      final play = StoreChildPlay(openStore(f, now: clock.now()), clock: clock);
      expect(await play.classesThisWeek('a'), 1, reason: '5 Dec 15:00, before the clock moves');
      clock.advance(const Duration(days: -1)); // 4 Dec 15:00
      expect(await play.classesThisWeek('a'), 1, reason: '4 Dec 15:00: the class is "tomorrow"');
      // No upper bound: further in the future still counts, next to a class today.
      expect(await countAt([local(12, 10)], viewing), 1, reason: '8 days ahead');
      expect(await countAt([local(4, 9), local(5, 10)], viewing), 2, reason: 'today + "tomorrow"');
    });
  });
}
