import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

/// A saved doc where L0 is done (2 classes), so the child is on L1.
ProgressDoc onL1() => ProgressDoc.fromJson({
      'schemaVersion': 1,
      'deviceId': '00000000000000000000000000000004',
      'settings': <String, dynamic>{},
      'profiles': {
        'default': {
          'lessons': {
            'L0': {'setup': <String, dynamic>{}, 'setupSeed': 0, 'sessionsCompleted': 2},
          },
          'events': <Object>[],
        },
      },
    });

void main() {
  final repo = LessonRepository(readAssetFile);

  ProgressService serviceOn(ProgressStore store, FakeClock clock, {int seed = 1}) =>
      ProgressService(store, clock, lessons: repo, random: Random(seed));

  Future<Map<String, dynamic>> lessonJson(ProgressStore store, String id) async {
    final doc = (await store.load()).toJson();
    final lessons = doc['profiles']['default']['lessons'] as Map<String, dynamic>;
    return (lessons[id] as Map<String, dynamic>?) ?? {};
  }

  // LIO-47: L0 comes first now, so the L1/L2 tests below start from a saved doc
  // where L0 is done ([onL1]). L0's own progress tests are in test/l0/.
  test('a new install starts at L0, session 1', () async {
    final p = serviceOn(InMemoryProgressStore(), FakeClock());
    expect(await p.currentLesson(), 'L0');
    final s = await p.startSession();
    expect((s.lessonId, s.sessionNumber), ('L0', 1));
  });

  test('after L0, L1, L1, then L2: 2 completed sessions per lesson', () async {
    final p = serviceOn(InMemoryProgressStore(onL1()), FakeClock());
    expect((await p.startSession()).lessonId, 'L1');
    await p.completeSession();
    expect(await p.currentLesson(), 'L1');
    final second = await p.startSession();
    expect((second.lessonId, second.sessionNumber), ('L1', 2));
    await p.completeSession();
    expect(await p.currentLesson(), 'L2');
    final third = await p.startSession();
    expect((third.lessonId, third.sessionNumber), ('L2', 1));
  });

  test('both sessions of a lesson use exactly the same setup and script',
      () async {
    final compiler = ScriptCompiler(await repo.palette());
    final l1 = await repo.load('L1');
    for (var seed = 0; seed < 20; seed++) {
      final p = serviceOn(InMemoryProgressStore(onL1()), FakeClock(), seed: seed);
      final s1 = await p.startSession();
      await p.completeSession();
      final s2 = await p.startSession();
      expect(s2.setup, s1.setup);
      expect(compiler.compile(l1, s2.setup), compiler.compile(l1, s1.setup));
    }
  });

  test('L2 color AND shape differ from L1 (through the service)', () async {
    for (var seed = 0; seed < 50; seed++) {
      final p = serviceOn(InMemoryProgressStore(onL1()), FakeClock(), seed: seed);
      final a = await p.startSession();
      await p.completeSession();
      await p.startSession();
      await p.completeSession();
      final b = await p.startSession();
      expect(b.lessonId, 'L2');
      expect(b.setup.slots['color1'], isNot(a.setup.slots['color1']));
      expect(b.setup.slots['shape1'], isNot(a.setup.slots['shape1']));
    }
  });

  test('days do not matter: one session per day still needs 2 sessions',
      () async {
    final clock = FakeClock();
    final p = serviceOn(InMemoryProgressStore(onL1()), clock);
    await p.startSession();
    await p.completeSession();
    clock.advance(const Duration(days: 1));
    expect(await p.currentLesson(), 'L1');
    clock.advance(const Duration(days: 30));
    expect(await p.currentLesson(), 'L1');
  });

  // LIO-47: was "2 sessions in the same hour". The board's rule is 1 hour between
  // classes, so the second class is 1 hour later. Days still do not matter.
  test('days do not matter: 2 sessions 1 hour apart on the same day move on to L2',
      () async {
    final clock = FakeClock();
    final p = serviceOn(InMemoryProgressStore(onL1()), clock);
    await p.startSession();
    await p.completeSession();
    clock.advance(const Duration(hours: 1));
    await p.startSession();
    await p.completeSession();
    expect(await p.currentLesson(), 'L2');
  });

  test('an unfinished session does not count, and keeps its setup', () async {
    final store = InMemoryProgressStore(onL1());
    final p = serviceOn(store, FakeClock());
    final first = await p.startSession(); // child leaves, never completes
    expect(await p.currentLesson(), 'L1');
    final again = await p.startSession();
    expect((again.lessonId, again.sessionNumber), ('L1', 1));
    expect(again.setup, first.setup);
    expect((await lessonJson(store, 'L1'))['sessionsCompleted'] ?? 0, 0);
  });

  test('completing a session records a sessionCompleted event', () async {
    final store = InMemoryProgressStore(onL1());
    final clock = FakeClock(DateTime.utc(2026, 11, 29, 9, 12));
    final p = serviceOn(store, clock);
    await p.startSession();
    await p.completeSession();
    clock.advance(const Duration(hours: 6));
    await p.startSession();
    await p.completeSession();
    final doc = (await store.load()).toJson();
    expect(doc['schemaVersion'], 1);
    final events = doc['profiles']['default']['events'] as List;
    expect(events, hasLength(2));
    expect(events.map((e) => e['type']), everyElement('sessionCompleted'));
    expect(events.map((e) => e['lessonId']), everyElement('L1'));
    expect(events.map((e) => e['id']).toSet(), hasLength(2));
    expect(DateTime.parse(events[0]['at'] as String),
        DateTime.utc(2026, 11, 29, 9, 12));
    expect((await lessonJson(store, 'L1'))['sessionsCompleted'], 2);
  });

  test('reset returns to L0 with nothing completed', () async {
    final store = InMemoryProgressStore(onL1());
    final p = serviceOn(store, FakeClock());
    for (var i = 0; i < 3; i++) {
      await p.startSession();
      await p.completeSession();
    }
    expect(await p.currentLesson(), 'L2');
    await p.reset();
    expect(await p.currentLesson(), 'L0');
    final s = await p.startSession();
    expect((s.lessonId, s.sessionNumber), ('L0', 1));
    expect((await lessonJson(store, 'L0'))['sessionsCompleted'] ?? 0, 0);
    expect((await lessonJson(store, 'L2'))['sessionsCompleted'] ?? 0, 0);
    final events = (await store.load()).toJson()['profiles']['default']['events'];
    expect(events, isEmpty);
  });

  test('language choice is saved', () async {
    final store = InMemoryProgressStore();
    await serviceOn(store, FakeClock()).setLanguage('ja');
    expect(await serviceOn(store, FakeClock()).language(), 'ja');
  });
}
