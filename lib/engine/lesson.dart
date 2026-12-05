import '../phrases/phrase_request.dart';

/// A lesson file could not be read: bad JSON, unknown step or say style,
/// missing field, or a broken `extends`.
class LessonFormatError implements Exception {
  LessonFormatError(this.message);
  final String message;
  @override
  String toString() => 'LessonFormatError: $message';
}

/// One named choice made once per lesson (e.g. `color1`), saved in progress
/// so that both sessions of a lesson use exactly the same values.
class SlotDef {
  const SlotDef({required this.kind, required this.from, this.notIn = const []});
  final String kind; // 'color' or 'shape'
  final String from; // palette pool name
  /// Values to avoid: another slot of this lesson (`color1`) or a slot of an
  /// earlier lesson (`L1.color1`).
  final List<String> notIn;
}

/// A lesson after `extends` has been resolved.
class LessonDef {
  LessonDef({
    required this.id,
    required this.sessions,
    required this.params,
    required this.setup,
    required this.steps,
    this.engine = session,
  });

  /// Played by `SessionRunner` from [steps] (L1, L2).
  static const session = 'session';

  /// Played by its own class screen, which reads the steps itself (L0, ADR-003).
  /// [steps] is empty for these lessons.
  static const classEngine = 'class';

  final String id;
  final int sessions;
  final String engine;
  final Map<String, Object?> params;
  final Map<String, SlotDef> setup; // in file order
  final List<StepDef> steps;
}

/// A value in a step: the name of a setup slot, or a literal palette value.
typedef ValueRef = String;

sealed class StepDef {
  const StepDef();
}

class IntroColorStep extends StepDef {
  const IntroColorStep(this.color);
  final ValueRef color;
}

class IntroShapeStep extends StepDef {
  const IntroShapeStep(this.shape, this.color, this.say);
  final ValueRef shape;
  final ValueRef color;
  final PhraseStyle say;
}

class ClearStep extends StepDef {
  const ClearStep();
}

/// A counting round: each tap adds one shape and the voice says the count.
class CountStep extends StepDef {
  const CountStep(this.shape, this.color, this.to, this.say);
  final ValueRef shape;
  final ValueRef color;

  /// An int, `"$param"`, or `{"randomInt": [min, max]}`.
  final Object to;
  final PhraseStyle say;
}

class CelebrateStep extends StepDef {
  const CelebrateStep();
}
