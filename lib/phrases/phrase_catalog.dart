import '../engine/lesson.dart';
import '../engine/palette.dart';
import '../engine/script_compiler.dart';
import '../engine/setup_resolver.dart';
import 'phrase_request.dart';

/// Lists every line any lesson can say, over every possible setup, plus the
/// fixed lines. This is the list of clips each language needs (ADR-001 §3).
class PhraseCatalog {
  PhraseCatalog(this.palette);
  final Palette palette;

  static const fixedLines = [
    PhraseRequest(PhraseStyle.invite),
    PhraseRequest(PhraseStyle.reprompt),
    PhraseRequest(PhraseStyle.celebrate),
  ];

  Set<PhraseRequest> enumerate(List<LessonDef> lessons) {
    final out = <PhraseRequest>{...fixedLines};
    final compiler = ScriptCompiler(palette);
    for (final lesson in lessons) {
      for (final slots in _allSetups(lesson)) {
        // Setup seeds only matter for random counts (none in L1–L2); a seed
        // range covers them once such lessons exist.
        for (var seed = 0; seed < 16; seed++) {
          for (final beat in compiler.compile(lesson, LessonSetup(slots: slots, setupSeed: seed))) {
            if (beat.phrase != null) out.add(beat.phrase!);
          }
        }
      }
    }
    return out;
  }

  /// Every combination of slot values. Rules against this lesson's own slots
  /// are applied; rules against earlier lessons are not, which only widens
  /// the list.
  List<Map<String, String>> _allSetups(LessonDef lesson) {
    var partial = [<String, String>{}];
    for (final e in lesson.setup.entries) {
      partial = [
        for (final p in partial)
          for (final v in palette.pool(e.value.from))
            if (!e.value.notIn.any((ref) => !ref.contains('.') && p[ref] == v)) {...p, e.key: v},
      ];
    }
    return partial;
  }
}
