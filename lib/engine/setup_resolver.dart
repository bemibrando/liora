import 'dart:math';

import '../progress/progress_doc.dart';
import 'lesson.dart';
import 'palette.dart';

/// The choices made once for a lesson. Saved in progress and reused for
/// every session of that lesson.
class LessonSetup {
  LessonSetup({required Map<String, String> slots, required this.setupSeed})
      : slots = Map.unmodifiable(slots);

  final Map<String, String> slots;

  /// Seed for any other non-position randomness in the script.
  final int setupSeed;

  @override
  bool operator ==(Object other) =>
      other is LessonSetup &&
      other.setupSeed == setupSeed &&
      other.slots.length == slots.length &&
      slots.entries.every((e) => other.slots[e.key] == e.value);

  @override
  int get hashCode => Object.hash(
      setupSeed, Object.hashAllUnordered(slots.entries.map((e) => Object.hash(e.key, e.value))));

  @override
  String toString() => 'LessonSetup($slots, seed $setupSeed)';
}

/// Picks a value for every setup slot of a lesson, avoiding the values
/// named in `notIn` (ADR-001 §2, step 2).
class SetupResolver {
  SetupResolver(this.palette);
  final Palette palette;

  /// Largest seed value; fits in a JSON number on every platform.
  static const maxSeed = 1 << 31;

  LessonSetup resolve(LessonDef lesson, ProgressDoc progress, Random rng) {
    final slots = <String, String>{};
    for (final e in lesson.setup.entries) {
      final avoid = {
        for (final ref in e.value.notIn) ?_lookup(ref, slots, progress),
      };
      var choices = [for (final v in palette.pool(e.value.from)) if (!avoid.contains(v)) v];
      // Never get stuck: if everything is excluded, allow the whole pool.
      if (choices.isEmpty) choices = palette.pool(e.value.from);
      slots[e.key] = choices[rng.nextInt(choices.length)];
    }
    return LessonSetup(slots: slots, setupSeed: rng.nextInt(maxSeed));
  }

  /// `color1` = a slot of this lesson; `L1.color1` = a saved slot of L1.
  String? _lookup(String ref, Map<String, String> own, ProgressDoc progress) {
    final dot = ref.indexOf('.');
    if (dot < 0) return own[ref];
    return progress.lessonSetup(ref.substring(0, dot))?.slots[ref.substring(dot + 1)];
  }
}
