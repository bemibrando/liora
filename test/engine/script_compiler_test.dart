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

  LessonSetup setupOf(String color, String shape, {int seed = 11}) =>
      LessonSetup(slots: {'color1': color, 'shape1': shape}, setupSeed: seed);

  for (final c in primaries) {
    for (final s in shapes) {
      group('L1 script for $c $s', () {
        late List<Beat> beats;
        setUp(() => beats = compiler.compile(l1, setupOf(c, s)));

        test('says color, shape, then 3 counting rounds to 3', () {
          final content = [
            for (final b in beats)
              if (b.phrase != null && !isFixedLine(b.phrase!)) b.phrase!
          ];
          expect(content, expectedL1Lines(c, s));
        });

        test('color intro, shape intro in that color, clear, then 9 shapes', () {
          final visuals = [for (final b in beats) if (b.visual != null) b.visual!];
          final iColor = visuals.indexWhere((v) => v is ShowColor);
          final iShape = visuals.indexWhere((v) => v is ShowShape);
          final iClear = visuals.indexWhere((v) => v is Clear);
          final iAdd = visuals.indexWhere((v) => v is AddShape);
          expect(iColor, greaterThanOrEqualTo(0));
          expect(iColor, lessThan(iShape));
          expect(iShape, lessThan(iClear));
          expect(iClear, lessThan(iAdd));

          expect((visuals[iColor] as ShowColor).color, c);
          final shown = visuals[iShape] as ShowShape;
          expect((shown.shape, shown.color), (s, c));

          final adds = visuals.whereType<AddShape>().toList();
          expect(adds, hasLength(9));
          for (final a in adds) {
            expect((a.shape, a.color), (s, c));
          }
          expect(visuals.last, isA<Celebrate>());
          expect(visuals.whereType<Celebrate>(), hasLength(1));
        });
      });
    }
  }

  test('same setup gives identical beats (session 2 = session 1)', () {
    final a = compiler.compile(l1, setupOf('yellow', 'triangle', seed: 99));
    final b = compiler.compile(l1, setupOf('yellow', 'triangle', seed: 99));
    expect(a, b);
  });
}
