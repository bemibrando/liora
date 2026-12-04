// AC-L0-1: the exact 9 steps and their order, read from the lesson data.
// AC-L0-2 (table): side taps per step. AC-L0-3: one clip per step, never joined.
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora_l0.dart';

void main() {
  late L0Lesson lesson;
  setUpAll(() async => lesson = await L0Lesson.load(readAssetFile));

  test('exactly these 9 steps, in this order, nothing inserted', () {
    final table = [
      (1, L0StepKind.music, null, Side.off, Side.off, null),
      (2, L0StepKind.color, 'col.red', Side.nothing, Side.next, null),
      (3, L0StepKind.shape, 'shp.circle', Side.back, Side.next, null),
      (4, L0StepKind.count, null, Side.off, Side.off, 3),
      (5, L0StepKind.color, 'col.red', Side.nothing, Side.next, null),
      (6, L0StepKind.shape, 'shp.circle', Side.back, Side.next, null),
      (7, L0StepKind.count, null, Side.off, Side.off, 3),
      (8, L0StepKind.celebration, null, Side.off, Side.off, null),
      (9, L0StepKind.calendar, 'cal.today', Side.off, Side.off, null),
    ];
    expect(lesson.steps, hasLength(9));
    for (var i = 0; i < 9; i++) {
      final s = lesson.steps[i];
      final (n, kind, clip, left, right, countTo) = table[i];
      expect((s.number, s.kind, s.clip, s.left, s.right, s.countTo),
          (n, kind, clip, left, right, countTo),
          reason: 'step ${i + 1}');
    }
  });

  test('the opening music plays only once (step 1)', () {
    expect(lesson.steps.where((s) => s.kind == L0StepKind.music), hasLength(1));
    expect(lesson.steps.first.kind, L0StepKind.music);
  });

  test('back never leads into a count, the celebration or the calendar', () {
    for (var i = 1; i < 9; i++) {
      if (lesson.steps[i].left == Side.back) {
        expect(lesson.steps[i - 1].kind, anyOf(L0StepKind.color, L0StepKind.shape),
            reason: 'step ${i + 1} goes back to step $i');
      }
    }
  });

  test('step clips are only col.red, shp.circle and cal.today', () {
    final clips = {for (final s in lesson.steps) s.clip}..remove(null);
    expect(clips, {'col.red', 'shp.circle', 'cal.today'});
  });

  test('L0 is played in 2 classes and loads through the lesson repository', () async {
    final repo = LessonRepository(readAssetFile);
    expect((await repo.catalog()).first, 'L0');
    final def = await repo.load('L0');
    expect((def.id, def.sessions), ('L0', 2));
  });
}
