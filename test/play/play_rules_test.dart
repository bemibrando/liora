import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Child play rules behind screens 6 and 11 (ADR-003 rev 2 §4; CTO final
/// table #4 and #5; LIO-71, LIO-72, LIO-68):
/// - met = at least 1 class of the level, practised = every class it needs
///   (2 for L0), never "learned";
/// - rest = 1 hour after that child's last class, derived from its events;
/// - the class count is a rolling last 7 days. The exact 6-vs-7-days edge is
///   NOT tested yet: it waits for Eli (LIO-83/LIO-84).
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
    // Midday times and whole days only: the exact edge (6 vs 7 days back,
    // calendar days vs 7×24 h) is not decided yet (LIO-83/LIO-84).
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
}
