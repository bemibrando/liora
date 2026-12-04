// AC-L0-7 (service level): 2 classes move on, 1 hour between classes, a clock set
// back never locks Start for more than 1 hour, the class counts in one write.
// AC-L0-8: the local record fields and the hidden reset.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/l0.dart';

class SettableClock implements Clock {
  SettableClock(this.value);
  DateTime value;
  @override
  DateTime now() => value;
}

void main() {
  final repo = LessonRepository(readAssetFile);
  ProgressService serviceOn(ProgressStore store, Clock clock) =>
      ProgressService(store, clock, lessons: repo, random: Random(1));
  final t0 = DateTime.utc(2026, 12, 4, 9);
  const counts = {
    1: StepCounts(), 2: StepCounts(idleHelpCount: 1), 3: StepCounts(backTapCount: 2),
    4: StepCounts(), 5: StepCounts(), 6: StepCounts(idleHelpCount: 2, backTapCount: 1),
    7: StepCounts(), 8: StepCounts(), 9: StepCounts(),
  };

  test('a new install starts at L0, class 1', () async {
    final p = serviceOn(InMemoryProgressStore(), FakeClock(t0));
    expect(await p.currentLesson(), 'L0');
    final s = await p.startSession();
    expect((s.lessonId, s.sessionNumber), ('L0', 1));
  });

  test('2 completed classes, 1 hour apart, move the child on to L1', () async {
    final clock = FakeClock(t0);
    final p = serviceOn(InMemoryProgressStore(), clock);
    await p.startSession();
    await p.completeSession(stickerDay: DateTime(2026, 12, 4), steps: counts);
    expect(await p.currentLesson(), 'L0');
    clock.advance(const Duration(hours: 1));
    final second = await p.startSession();
    expect((second.lessonId, second.sessionNumber), ('L0', 2));
    await p.completeSession(stickerDay: DateTime(2026, 12, 4), steps: counts);
    expect(await p.currentLesson(), 'L1');
  });

  test('an unfinished class does not count', () async {
    final store = RecordingStore();
    final p = serviceOn(store, FakeClock(t0));
    await p.startSession(); // the child leaves before the sticker
    await p.startSession();
    expect(await p.currentLesson(), 'L0');
    expect(sessionsOf((await store.load()).toJson(), 'L0'), 0);
    expect(eventsOf((await store.load()).toJson()), isEmpty);
    expect(await p.restUntil(), isNull);
  });

  test('the class counts in one write: count, sticker and step counts saved together',
      () async {
    final store = RecordingStore();
    final p = serviceOn(store, FakeClock(t0));
    await p.startSession();
    final before = store.saves.length;
    await p.completeSession(stickerDay: DateTime(2026, 12, 4), steps: counts);
    expect(store.saves.length - before, 1, reason: 'exactly one save');
    final saved = store.saves.last;
    expect(sessionsOf(saved, 'L0'), 1);
    final e = eventsOf(saved).single;
    expect(e.keys.toSet(), {'id', 'type', 'lessonId', 'at', 'sticker', 'steps'},
        reason: 'only these fields; no personal data');
    expect((e['type'], e['lessonId'], e['sticker']), ('sessionCompleted', 'L0', '2026-12-04'));
    expect(DateTime.parse(e['at'] as String), t0);
    final steps = (e['steps'] as Map).cast<String, dynamic>();
    expect(steps.keys.toSet(), {for (var n = 1; n <= 9; n++) '$n'});
    for (final entry in counts.entries) {
      final m = (steps['${entry.key}'] as Map).cast<String, dynamic>();
      expect(m.keys.toSet(), {'idleHelpCount', 'backTapCount'});
    }
    expect(steps['2'], {'idleHelpCount': 1, 'backTapCount': 0});
    expect(steps['3'], {'idleHelpCount': 0, 'backTapCount': 2});
    expect(steps['6'], {'idleHelpCount': 2, 'backTapCount': 1});
  });

  test('sticker and step counts survive an app restart (file store)', () async {
    final dir = Directory.systemTemp.createTempSync('liora_l0_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/progress.json');
    final p = serviceOn(JsonFileProgressStore(file), FakeClock(t0));
    await p.startSession();
    await p.completeSession(stickerDay: DateTime(2026, 12, 4), steps: counts);
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final e = eventsOf(json).single;
    expect(e['sticker'], '2026-12-04');
    expect((e['steps'] as Map)['3'], {'idleHelpCount': 0, 'backTapCount': 2});
    final again = serviceOn(JsonFileProgressStore(file), FakeClock(t0));
    expect(await again.restUntil(), t0.add(const Duration(hours: 1)));
  });

  group('1 hour between classes', () {
    test('Start rests for exactly 1 hour after each completed class', () async {
      final clock = FakeClock(t0);
      final p = serviceOn(InMemoryProgressStore(), clock);
      expect(await p.restUntil(), isNull);
      await p.startSession();
      await p.completeSession(stickerDay: DateTime(2026, 12, 4));
      final until = t0.add(const Duration(hours: 1));
      expect(await p.restUntil(), until);
      clock.advance(const Duration(minutes: 59, seconds: 59));
      expect(await p.restUntil(), until);
      clock.advance(const Duration(seconds: 1));
      expect(await p.restUntil(), isNull);
      // Also after the second class (the child is on L1 now).
      await p.startSession();
      await p.completeSession(stickerDay: DateTime(2026, 12, 4));
      expect(await p.restUntil(), clock.now().add(const Duration(hours: 1)));
    });

    test('not 2 hours: Start is free 1 hour after the class', () async {
      final clock = FakeClock(t0);
      final p = serviceOn(InMemoryProgressStore(), clock);
      await p.startSession();
      await p.completeSession(stickerDay: DateTime(2026, 12, 4));
      clock.advance(const Duration(hours: 1, minutes: 1));
      expect(await p.restUntil(), isNull);
    });

    for (final back in [const Duration(minutes: 30), const Duration(hours: 5), const Duration(days: 3)]) {
      test('clock set back by $back: Start is locked for at most 1 hour from then', () async {
        final store = InMemoryProgressStore();
        final p = serviceOn(store, FakeClock(t0));
        await p.startSession();
        await p.completeSession(stickerDay: DateTime(2026, 12, 4));

        final clock = SettableClock(t0.subtract(back));
        final q = serviceOn(store, clock);
        final until = await q.restUntil();
        if (until != null) {
          expect(until.isAfter(clock.value.add(const Duration(hours: 1))), isFalse,
              reason: 'locked until $until, more than 1 hour after ${clock.value}');
        }
        clock.value = clock.value.add(const Duration(hours: 1, seconds: 1));
        expect(await q.restUntil(), isNull, reason: 'free 1 hour after the clock went back');
        // Also after an app restart on the set-back clock.
        expect(await serviceOn(store, clock).restUntil(), isNull);
      });
    }
  });

  test('the hidden reset: back to L0, nothing completed, no events, no rest', () async {
    final store = RecordingStore();
    final clock = FakeClock(t0);
    final p = serviceOn(store, clock);
    for (var i = 0; i < 2; i++) {
      await p.startSession();
      await p.completeSession(stickerDay: DateTime(2026, 12, 4), steps: counts);
      clock.advance(const Duration(hours: 1));
    }
    expect(await p.currentLesson(), 'L1');
    await p.reset();
    expect(await p.currentLesson(), 'L0');
    expect(await p.restUntil(), isNull);
    final doc = (await store.load()).toJson();
    expect(sessionsOf(doc, 'L0'), 0);
    expect(eventsOf(doc), isEmpty);
    final s = await p.startSession();
    expect((s.lessonId, s.sessionNumber), ('L0', 1));
  });
}
