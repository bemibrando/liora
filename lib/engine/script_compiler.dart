import 'dart:math';

import '../phrases/phrase_request.dart';
import 'beat.dart';
import 'lesson.dart';
import 'palette.dart';
import 'setup_resolver.dart';

/// Turns a lesson and its setup into the flat list of beats one session
/// plays (ADR-001 §2, step 3). Uses only [LessonSetup.setupSeed] for
/// randomness, so every session of a lesson gets the same script.
class ScriptCompiler {
  ScriptCompiler(this.palette);
  final Palette palette;

  List<Beat> compile(LessonDef lesson, LessonSetup setup) {
    final rng = Random(setup.setupSeed);
    String value(ValueRef ref) => setup.slots[ref] ?? ref;

    final beats = <Beat>[];
    void clearScreen() {
      if (beats.isNotEmpty && beats.last.visual is Clear) return;
      beats.add(const Beat(visual: Clear(), advance: Advance.onVoiceEnd));
    }

    for (final step in lesson.steps) {
      switch (step) {
        case IntroColorStep(:final color):
          final c = value(color);
          beats.add(Beat(
              visual: ShowColor(c),
              phrase: PhraseRequest(PhraseStyle.color, color: c),
              advance: Advance.onVoiceEnd));
        case IntroShapeStep(:final shape, :final color, :final say):
          final s = value(shape), c = value(color);
          beats.add(Beat(
              visual: ShowShape(s, c),
              phrase: PhraseRequest.forStyle(say, shape: s, color: c),
              advance: Advance.onVoiceEnd));
        case ClearStep():
          clearScreen();
        case CountStep(:final shape, :final color, :final to, :final say):
          final s = value(shape), c = value(color);
          final total = _count(to, lesson, rng);
          // Every round starts from a clear screen and a spoken invitation.
          clearScreen();
          beats.add(const Beat(
              phrase: PhraseRequest(PhraseStyle.invite), advance: Advance.onTap));
          for (var n = 1; n <= total; n++) {
            beats.add(Beat(
                visual: AddShape(s, c),
                phrase: PhraseRequest.forStyle(say, n: n, shape: s, color: c),
                advance: n < total ? Advance.onTap : Advance.onVoiceEnd));
          }
        case CelebrateStep():
          beats.add(const Beat(
              visual: Celebrate(),
              phrase: PhraseRequest(PhraseStyle.celebrate),
              advance: Advance.onVoiceEnd));
      }
    }
    return List.unmodifiable(beats);
  }

  static int _count(Object to, LessonDef lesson, Random rng) {
    if (to is int) return to;
    if (to is String) {
      final v = lesson.params[to.substring(1)];
      if (v is int && v > 0) return v;
      throw StateError('${lesson.id}: param "$to" is not a positive number');
    }
    final range = ((to as Map)['randomInt'] as List).cast<int>();
    return range[0] + rng.nextInt(range[1] - range[0] + 1);
  }
}
