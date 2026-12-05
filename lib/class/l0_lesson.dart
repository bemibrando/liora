import 'dart:convert';

import '../engine/assets.dart';
import '../engine/lesson.dart';

/// What a step of a class shows (board plan `l0-class-plan`, LIO-19).
enum L0StepKind { music, color, shape, count, celebration, calendar }

/// What a quick tap on one half of the screen does on a step.
enum Side {
  /// Side taps are off (they may still be count touches).
  off,

  /// Go to the next step.
  next,

  /// Go back to the step before (only ever a color or shape step).
  back,

  /// Nothing happens and nothing is said.
  nothing,
}

/// One step of the class, read from `assets/lessons/L0.json`.
class L0Step {
  const L0Step({
    required this.number,
    required this.kind,
    required this.left,
    required this.right,
    this.clip,
    this.music,
    this.color,
    this.shape,
    this.countTo,
  });

  /// 1-based position in the class.
  final int number;
  final L0StepKind kind;

  /// The step's voice key (`col.red`, `shp.circle`, `cal.today`), else null.
  final String? clip;

  /// Lesson content: the learning colour name (`red`) of a color step, and
  /// the shape (`circle`) of a shape or count step. A shape with no colour is
  /// drawn in L0's neutral colour.
  final String? color, shape;

  /// Music key played when the step starts (`music.open`, `music.close`).
  final String? music;

  final Side left, right;

  /// How many to count to on a count step, else null.
  final int? countTo;

  bool get isTapStep => right == Side.next;
}

/// A class lesson file (`"engine": "class"`), so new classes need data, not code.
class L0Lesson {
  L0Lesson._(this.id, this.steps);

  final String id;
  final List<L0Step> steps;

  static const path = 'assets/lessons/L0.json';

  static Future<L0Lesson> load(AssetReader read, {String path = path}) async {
    final Object? json;
    try {
      json = jsonDecode(await read(path));
    } on FormatException catch (e) {
      throw LessonFormatError('$path: ${e.message}');
    }
    Never bad(String what) => throw LessonFormatError('$path: $what');
    if (json is! Map<String, dynamic>) bad('not an object');
    if (json['engine'] != LessonDef.classEngine) bad('"engine" must be "class"');
    final raw = json['steps'];
    if (raw is! List || raw.isEmpty) bad('"steps" must be a non-empty list');

    T byName<T extends Enum>(List<T> values, Object? name, String field, int n) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      bad('step $n: unknown $field "$name"');
    }

    final steps = <L0Step>[];
    for (var i = 0; i < raw.length; i++) {
      final n = i + 1;
      final s = raw[i];
      if (s is! Map<String, dynamic>) bad('step $n must be an object');
      final kind = byName(L0StepKind.values, s['kind'], 'kind', n);
      final countTo = s['countTo'];
      if (kind == L0StepKind.count && (countTo is! int || countTo < 1)) {
        bad('step $n: a count needs "countTo" ≥ 1');
      }
      final step = L0Step(
        number: n,
        kind: kind,
        clip: s['clip'] as String?,
        music: s['music'] as String?,
        color: s['color'] as String?,
        shape: s['shape'] as String?,
        left: byName(Side.values, s['left'] ?? 'off', 'left', n),
        right: byName(Side.values, s['right'] ?? 'off', 'right', n),
        countTo: kind == L0StepKind.count ? countTo as int : null,
      );
      if (step.left == Side.back) {
        final before = i == 0 ? null : steps[i - 1].kind;
        if (before != L0StepKind.color && before != L0StepKind.shape) {
          bad('step $n: back may only lead to a color or shape step');
        }
      }
      if (step.right == Side.back) bad('step $n: the right side never goes back');
      steps.add(step);
    }
    return L0Lesson._(json['id'] as String? ?? 'L0', List.unmodifiable(steps));
  }
}
