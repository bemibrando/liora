// AC-L0-7 (on screen): the class counts in the same write that places the sticker;
// a kill or backgrounding before that leaves it unfinished and the next class starts
// at step 1; the calendar day is the local date when step 9 starts.
// AC-L0-5/8: per-step-index counts in the record. AC-L0-8: no network calls.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l0.dart';

class _CountingHttp extends HttpOverrides {
  int created = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    created++;
    throw StateError('L0 must not open a network connection');
  }
}

void main() {
  testWidgets('touching today places the sticker and saves the class in that one write; '
      'home about 2 s later', (tester) async {
    final h = await pumpL0(tester);
    await h.playTo(9);
    await h.calm();
    expect(sessionsOf((await h.store.load()).toJson(), 'L0'), 0);
    expect(h.store.saves.where((s) => eventsOf(s).isNotEmpty), isEmpty,
        reason: 'nothing about this class is saved before today is touched');

    final touchedAt = h.elapsed;
    await h.tapToday();
    await h.wait(const Duration(milliseconds: 200));
    expect(h.has('l0-sticker'), isTrue);
    final counting = [
      for (var i = 0; i < h.store.saves.length; i++)
        if (sessionsOf(h.store.saves[i], 'L0') == 1) i
    ];
    expect(counting, isNotEmpty, reason: 'the class was saved at the touch');
    final first = counting.first;
    expect(h.store.saveTimes[first] - touchedAt, lessThanOrEqualTo(const Duration(milliseconds: 250)));
    final e = eventsOf(h.store.saves[first]).single;
    expect(e['sticker'], '2026-12-04', reason: 'sticker in the same write as the count');
    expect(e['lessonId'], 'L0');
    expect(h.home, isFalse);

    await h.waitUntil(() => h.home, timeout: homeMax, what: 'home');
    expect(h.homeAt.single - touchedAt, greaterThanOrEqualTo(homeMin));
    expect(h.homeAt.single - touchedAt, lessThanOrEqualTo(homeMax));
    await h.wait(const Duration(seconds: 3));
    expect(h.homeAt, hasLength(1), reason: 'home once');
    expect(eventsOf((await h.store.load()).toJson()), hasLength(1), reason: 'counted once');
    await h.close();
  });

  testWidgets('a kill in the 2 s after the sticker still counts the class', (tester) async {
    final h = await pumpL0(tester);
    await h.playTo(9);
    await h.calm();
    await h.tapToday();
    await h.wait(const Duration(milliseconds: 300));
    await h.close(); // the app is killed before it goes home
    expect(sessionsOf((await h.store.load()).toJson(), 'L0'), 1);
  });

  final killPoints = <(String, Future<void> Function(L0Harness))>[
    for (var s = 1; s <= 9; s++)
      ('step $s', (h) async {
        if (s > 1) await h.playTo(s);
        await h.wait(const Duration(milliseconds: 300));
      }),
    ('step 4 with 2 circles', (h) async {
      await h.playTo(4);
      for (var i = 0; i < 2; i++) {
        await h.calm();
        await h.tapAt(h.size.center(Offset.zero));
      }
    }),
    ('step 7 during the total', (h) async {
      await h.playTo(7);
      for (var i = 0; i < 3; i++) {
        await h.calm();
        await h.tapAt(h.size.center(Offset.zero));
      }
      await h.waitUntil(() => h.clips.voiceIds.last == 'tot.3' && h.clips.voicePlaying);
    }),
  ];

  for (final (where, reach) in killPoints) {
    for (final background in [false, true]) {
      testWidgets('${background ? 'backgrounded, then killed' : 'killed'} at $where: the class '
          'does not count and the next class starts at step 1', (tester) async {
        final store = RecordingStore();
        final h = await pumpL0(tester, store: store);
        await reach(h);
        if (background) {
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
          await h.wait(const Duration(seconds: 2));
        }
        await h.close();
        if (background) {
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }
        final doc = (await store.load()).toJson();
        expect(sessionsOf(doc, 'L0'), 0);
        expect(eventsOf(doc), isEmpty);
        expect(await h.progress.restUntil(), isNull);

        final again = await pumpL0(tester, store: store);
        expect(again.step, 1);
        expect(again.clips.ids.first, 'music.open');
        await again.waitStep(2);
        expect(again.clips.voiceIds.first, 'col.red');
        await again.close();
      });
    }
  }

  testWidgets('step 9 starts before midnight, today touched after: the sticker is for the '
      'day step 9 started (local date)', (tester) async {
    final h = await pumpL0(tester, start: DateTime(2026, 12, 4, 23, 57));
    await h.playTo(9);
    final now = h.clock.now().toLocal();
    expect(now.day, 4, reason: 'test setup: step 9 must start before midnight');
    await h.wait(DateTime(2026, 12, 5, 0, 0, 10).difference(now));
    expect(h.clock.now().toLocal().day, 5);
    await h.tapToday();
    await h.wait(const Duration(milliseconds: 300));
    expect(eventsOf((await h.store.load()).toJson()).single['sticker'], '2026-12-04');
    await h.close();
  });

  testWidgets('step 9 starts after midnight: the sticker is for the new day', (tester) async {
    final h = await pumpL0(tester, start: DateTime(2026, 12, 4, 23, 59, 50));
    await h.playTo(9);
    expect(h.clock.now().toLocal().day, 5, reason: 'test setup');
    await h.calm();
    await h.tapToday();
    await h.wait(const Duration(milliseconds: 300));
    expect(eventsOf((await h.store.load()).toJson()).single['sticker'], '2026-12-05');
    await h.close();
  });

  testWidgets('help and back taps are counted per step index (1–9) in the class record',
      (tester) async {
    final h = await pumpL0(tester);
    await h.playTo(2);
    await h.waitUntil(() => h.has('l0-help-glow'), timeout: const Duration(seconds: 15));
    await h.playTo(3);
    await h.calm();
    await h.tapLeft(); // back to 2 (counted on step 3)
    await h.playTo(5);
    await h.waitUntil(() => h.has('l0-help-glow'), timeout: const Duration(seconds: 15));
    await h.playTo(6);
    for (var i = 0; i < 2; i++) {
      await h.calm();
      await h.tapLeft(); // back to 5 (counted on step 6)
      await h.waitStep(5);
      await h.calm();
      await h.tapRight();
      await h.waitStep(6);
    }
    await h.playAll();
    final steps = (eventsOf((await h.store.load()).toJson()).single['steps'] as Map)
        .cast<String, dynamic>();
    expect(steps.keys.toSet(), {for (var n = 1; n <= 9; n++) '$n'});
    int idle(int n) => (steps['$n'] as Map)['idleHelpCount'] as int;
    int back(int n) => (steps['$n'] as Map)['backTapCount'] as int;
    expect([for (var n = 1; n <= 9; n++) idle(n)], [0, 1, 0, 0, 1, 0, 0, 0, 0]);
    expect([back(3), back(6)], [1, 2]);
    for (final n in [1, 4, 7, 8, 9]) {
      expect(back(n), 0, reason: 'step $n has no back');
    }
    await h.close();
  });

  testWidgets('a whole class makes no network call', (tester) async {
    final http = _CountingHttp();
    final previous = HttpOverrides.current;
    HttpOverrides.global = http;
    addTearDown(() => HttpOverrides.global = previous);
    final h = await pumpL0(tester);
    await h.playAll();
    expect(http.created, 0);
    await h.close();
  });
}
