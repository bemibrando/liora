import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

void main() {
  final repo = LessonRepository(readAssetFile);

  // LIO-47: L0 is now the first lesson for every child (board, LIO-17 v4; l0-engineering-plan).
  test('catalog starts with L0, L1, L2 and every listed lesson loads', () async {
    final ids = await repo.catalog();
    expect(ids.take(3), ['L0', 'L1', 'L2']);
    for (final id in ids) {
      final lesson = await repo.load(id);
      expect(lesson.id, id);
    }
  });

  test('L0, L1 and L2 are each played in 2 sessions', () async {
    expect((await repo.load('L0')).sessions, 2);
    expect((await repo.load('L1')).sessions, 2);
    expect((await repo.load('L2')).sessions, 2);
  });

  test('palette pools: 3 primaries and 3 shapes', () async {
    final palette = await repo.palette();
    expect(palette.pool('primaries'), unorderedEquals(primaries));
    expect(palette.pool('shapes'), unorderedEquals(shapes));
  });

  test('L2 extends L1: same script for the same setup', () async {
    final palette = await repo.palette();
    final l1 = await repo.load('L1');
    final l2 = await repo.load('L2');
    final setup = LessonSetup(
        slots: {'color1': 'blue', 'shape1': 'square'}, setupSeed: 5);
    final compiler = ScriptCompiler(palette);
    expect(compiler.compile(l2, setup), compiler.compile(l1, setup));
  });

  group('invalid lesson files are load errors', () {
    LessonRepository repoWith(String json) {
      final files = preloadJsonAssets()..['assets/lessons/L99.json'] = json;
      return LessonRepository(mapReader(files));
    }

    test('unknown step', () {
      final r = repoWith('{"id":"L99","sessions":2,"setup":{},'
          '"steps":[{"do":"dance"}]}');
      expect(r.load('L99'), throwsA(isA<LessonFormatError>()));
    });

    test('unknown say style', () {
      final r = repoWith('{"id":"L99","sessions":2,'
          '"setup":{"c":{"kind":"color","from":"primaries"},'
          '"s":{"kind":"shape","from":"shapes"}},'
          '"steps":[{"do":"count","shape":"s","color":"c","to":3,"say":"shout"}]}');
      expect(r.load('L99'), throwsA(isA<LessonFormatError>()));
    });

    test('not JSON', () {
      final r = repoWith('{ not json');
      expect(r.load('L99'), throwsA(isA<LessonFormatError>()));
    });
  });
}
