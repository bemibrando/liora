import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

void main() {
  late ScriptCompiler compiler;
  late LessonDef l1;

  setUpAll(() async {
    final repo = LessonRepository(readAssetFile);
    compiler = ScriptCompiler(await repo.palette());
    l1 = await repo.load('L1');
  });

  List<Beat> beatsFor(String color, String shape) => compiler.compile(
      l1, LessonSetup(slots: {'color1': color, 'shape1': shape}, setupSeed: 7));

  SessionRunner runnerFor(
    List<Beat> beats,
    FakeVoiceOut voice, {
    int seed = 1,
    Size size = const Size(360, 640),
    EdgeInsets insets = EdgeInsets.zero,
    void Function()? onCompleted,
  }) =>
      SessionRunner(beats, const PlacementEngine(), voice,
          sessionSeed: seed, size: size, insets: insets, onCompleted: onCompleted);

  /// Rects on screen while the line "<n> ..." of round [style] was spoken.
  List<Rect> rectsAt(SessionLog log, PhraseStyle style, int n) => [
        for (final r in log.spoken.firstWhere(
                (s) => s.line.style == style && s.line.n == n).shapes)
          r.rect
      ];

  for (final c in primaries) {
    for (final s in shapes) {
      test('$c $s: full session speaks the right lines in order, no overlap',
          () async {
        final voice = FakeVoiceOut();
        final runner = runnerFor(beatsFor(c, s), voice);
        final log = await driveSession(runner, voice);
        expect(log.contentLines, expectedL1Lines(c, s));
        expect(voice.overlaps, 0, reason: 'voice lines must never overlap');
        expect(runner.state.value.completed, isTrue);
        runner.dispose();
      });
    }
  }

  test('when "<n>" is spoken there are exactly n shapes of the lesson shape '
      'and color on screen (each round starts from a clear screen)', () async {
    final voice = FakeVoiceOut();
    final runner = runnerFor(beatsFor('blue', 'triangle'), voice);
    final log = await driveSession(runner, voice);
    final counting = log.spoken.where((s) => isCountingLine(s.line)).toList();
    expect(counting, hasLength(9));
    for (final s in counting) {
      expect(s.shapes, hasLength(s.line.n));
      for (final shape in s.shapes) {
        expect((shape.shape, shape.color), ('triangle', 'blue'));
      }
    }
    runner.dispose();
  });

  test('each accepted tap adds exactly one shape (never two)', () async {
    final voice = FakeVoiceOut();
    final runner = runnerFor(beatsFor('red', 'circle'), voice);
    final log = await driveSession(runner, voice);
    var added = 0;
    for (final t in log.taps) {
      final grew = t.shapesAfter - t.shapesBefore;
      expect(grew, lessThanOrEqualTo(1));
      if (t.shapesAfter != t.shapesBefore && t.shapesAfter > 0) {
        // Either one more shape, or the first shape of a new (cleared) round.
        expect(t.shapesAfter == t.shapesBefore + 1 || t.shapesAfter == 1, isTrue);
        added++;
      }
    }
    expect(added, 9);
    runner.dispose();
  });

  test('taps while the voice is speaking never start another line '
      'and never change the screen', () async {
    for (var seed = 0; seed < 10; seed++) {
      final voice = FakeVoiceOut();
      final runner = runnerFor(beatsFor('yellow', 'square'), voice);
      final log = await driveSession(runner, voice, chaos: Random(seed));
      final duringVoice = log.taps.where((t) => t.whileSpeaking).toList();
      expect(duringVoice, isNotEmpty);
      for (final t in duringVoice) {
        expect(t.linesAfter, t.linesBefore);
        expect(t.shapesAfter, t.shapesBefore);
      }
      runner.dispose();
    }
  });

  test('no failure state: random tapping still finishes the exact lesson',
      () async {
    for (var seed = 0; seed < 30; seed++) {
      final voice = FakeVoiceOut();
      final runner = runnerFor(beatsFor('red', 'square'), voice, seed: seed);
      final log = await driveSession(runner, voice, chaos: Random(seed));
      expect(log.contentLines, expectedL1Lines('red', 'square'));
      expect(voice.overlaps, 0);
      expect(log.taps.every((t) => t.shapesAfter <= 3), isTrue);
      expect(runner.state.value.completed, isTrue);
      runner.dispose();
    }
  });

  test('new spots each round', () async {
    for (var seed = 0; seed < 20; seed++) {
      final voice = FakeVoiceOut();
      final runner = runnerFor(beatsFor('red', 'circle'), voice, seed: seed);
      final log = await driveSession(runner, voice);
      final r1 = rectsAt(log, PhraseStyle.number, 3);
      final r2 = rectsAt(log, PhraseStyle.numberShape, 3);
      final r3 = rectsAt(log, PhraseStyle.numberShapeColor, 3);
      expect(r2, isNot(r1));
      expect(r3, isNot(r2));
      runner.dispose();
    }
  });

  test('same session seed gives the same positions; a new session seed only '
      'changes positions', () async {
    Future<SessionLog> play(int seed) async {
      final voice = FakeVoiceOut();
      final runner = runnerFor(beatsFor('blue', 'circle'), voice, seed: seed);
      final log = await driveSession(runner, voice);
      runner.dispose();
      return log;
    }

    final a = await play(1), a2 = await play(1), b = await play(2);
    expect(rectsAt(a2, PhraseStyle.number, 3), rectsAt(a, PhraseStyle.number, 3));
    expect(b.contentLines, a.contentLines);
    expect(rectsAt(b, PhraseStyle.number, 3),
        isNot(rectsAt(a, PhraseStyle.number, 3)));
  });

  for (final entry in testScreens.entries) {
    test('shapes never overlap and stay inside safe margins: ${entry.key}',
        () async {
      final (size, insets) = entry.value;
      final safe = safeRect(size, insets);
      for (var seed = 0; seed < 25; seed++) {
        final voice = FakeVoiceOut();
        final runner = runnerFor(beatsFor('red', 'triangle'), voice,
            seed: seed, size: size, insets: insets);
        final log = await driveSession(runner, voice);
        for (final s in log.spoken) {
          final rects = [for (final x in s.shapes) x.rect];
          expect(anyOverlap(rects), isFalse);
          for (final r in rects) {
            expect(insideRect(r, safe), isTrue, reason: '$r outside $safe');
          }
        }
        runner.dispose();
      }
    });
  }

  test('rotation mid-round keeps the count and re-lays out inside the new '
      'safe area without overlaps', () async {
    final voice = FakeVoiceOut();
    final runner = runnerFor(beatsFor('red', 'circle'), voice,
        size: const Size(360, 640), insets: const EdgeInsets.only(top: 24));
    await driveSession(runner, voice,
        stopWhen: (v) =>
            v.lines.isNotEmpty &&
            v.lines.last == const PhraseRequest(PhraseStyle.numberShape, n: 2, shape: 'circle'));
    expect(runner.state.value.shapesOnScreen, hasLength(2));

    const newSize = Size(640, 360);
    const newInsets = EdgeInsets.only(left: 48);
    runner.resize(newSize, newInsets);
    await flush();
    final rects = [for (final s in runner.state.value.shapesOnScreen) s.rect];
    expect(rects, hasLength(2));
    expect(anyOverlap(rects), isFalse);
    for (final r in rects) {
      expect(insideRect(r, safeRect(newSize, newInsets)), isTrue);
    }
    runner.dispose();
  });

  test('session completes once, when the celebration starts', () async {
    final voice = FakeVoiceOut();
    late SessionRunner runner;
    final beats = beatsFor('yellow', 'circle');
    final atCompletion = <Visual?>[];
    runner = runnerFor(beats, voice,
        onCompleted: () => atCompletion.add(beats[runner.state.value.beatIndex].visual));
    await driveSession(runner, voice);
    expect(atCompletion, hasLength(1));
    expect(atCompletion.single, isA<Celebrate>());
    expect(runner.state.value.completed, isTrue);
    runner.dispose();
  });

  test('a session left before the celebration is not completed', () async {
    final voice = FakeVoiceOut();
    var completions = 0;
    final runner = runnerFor(beatsFor('blue', 'square'), voice,
        onCompleted: () => completions++);
    await driveSession(runner, voice,
        stopWhen: (v) =>
            v.lines.isNotEmpty &&
            v.lines.last ==
                const PhraseRequest(PhraseStyle.numberShapeColor,
                    n: 3, shape: 'square', color: 'blue'));
    expect(completions, 0);
    expect(runner.state.value.completed, isFalse);
    runner.dispose();
  });
}
