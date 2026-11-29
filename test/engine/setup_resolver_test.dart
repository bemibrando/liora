import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

ProgressDoc progressWithL1(String color, String shape) => ProgressDoc.fromJson({
      'schemaVersion': 1,
      'deviceId': '00000000000000000000000000000001',
      'settings': {'language': 'en'},
      'profiles': {
        'default': {
          'lessons': {
            'L1': {
              'setup': {'color1': color, 'shape1': shape},
              'setupSeed': 81723,
              'sessionsCompleted': 2,
            },
          },
          'events': <Object>[],
        },
      },
    });

void main() {
  late SetupResolver resolver;
  late LessonDef l1, l2;

  setUpAll(() async {
    final repo = LessonRepository(readAssetFile);
    resolver = SetupResolver(await repo.palette());
    l1 = await repo.load('L1');
    l2 = await repo.load('L2');
  });

  test('L1 picks one primary color and one shape', () {
    for (var seed = 0; seed < 200; seed++) {
      final s = resolver.resolve(l1, ProgressDoc.empty(), Random(seed));
      expect(primaries, contains(s.slots['color1']));
      expect(shapes, contains(s.slots['shape1']));
    }
  });

  test('L1 can pick every color x shape combination', () {
    final seen = <String>{};
    for (var seed = 0; seed < 500; seed++) {
      final s = resolver.resolve(l1, ProgressDoc.empty(), Random(seed));
      seen.add('${s.slots['color1']}/${s.slots['shape1']}');
    }
    expect(seen, hasLength(9));
  });

  test('same random seed gives the same setup', () {
    for (var seed = 0; seed < 50; seed++) {
      expect(resolver.resolve(l1, ProgressDoc.empty(), Random(seed)),
          resolver.resolve(l1, ProgressDoc.empty(), Random(seed)));
    }
  });

  for (final c in primaries) {
    for (final sh in shapes) {
      test('L2 color AND shape differ from L1 ($c $sh)', () {
        final seen = <String>{};
        for (var seed = 0; seed < 200; seed++) {
          final s = resolver.resolve(l2, progressWithL1(c, sh), Random(seed));
          expect(s.slots['color1'], isNot(c));
          expect(s.slots['shape1'], isNot(sh));
          expect(primaries, contains(s.slots['color1']));
          expect(shapes, contains(s.slots['shape1']));
          seen.add('${s.slots['color1']}/${s.slots['shape1']}');
        }
        // 2 remaining colors x 2 remaining shapes are all reachable.
        expect(seen, hasLength(4));
      });
    }
  }

  test('L2 still resolves when L1 has no saved setup (e.g. after reset)', () {
    final s = resolver.resolve(l2, ProgressDoc.empty(), Random(3));
    expect(primaries, contains(s.slots['color1']));
    expect(shapes, contains(s.slots['shape1']));
  });
}
