# Test contract: the interfaces the L1–L2 tests compile against

Source: ADR-001 §8 (LIO-3). Where the ADR named a method but not its exact Dart signature, the tests fix it as below. Items marked **(added)** are not in the ADR; the CTO approves them together with the tests.
Package name: `liora`. Tests import everything through `test/support/liora.dart`, which re-exports
`lib/{audio/audio, engine/engine, layout/layout, phrases/phrases, progress/progress, ui/ui}.dart`.

## engine
```dart
typedef AssetReader = Future<String> Function(String assetPath); // throws if the asset is missing
class LessonFormatError implements Exception
class LessonDef { String get id; int get sessions; }
class Palette { List<String> pool(String name); }                 // 'primaries', 'shapes', 'mixes'
class LessonRepository {
  LessonRepository(AssetReader read);                             // reads assets/lessons/<id>.json
  Future<List<String>> catalog();                                 // catalog order, only lessons whose file exists
  Future<LessonDef> load(String id);                              // throws LessonFormatError (bad JSON, unknown step/say)
  Future<Palette> palette();                                      // (added) assets/lessons/palette.json
}
class LessonSetup { LessonSetup({required Map<String,String> slots, required int setupSeed}); == by value }
class SetupResolver { SetupResolver(Palette); LessonSetup resolve(LessonDef, ProgressDoc, Random); }
class ScriptCompiler { ScriptCompiler(Palette); List<Beat> compile(LessonDef, LessonSetup); }
enum Advance { onTap, onVoiceEnd }
class Beat { Visual? visual; PhraseRequest? phrase; Advance advance; == by value }
sealed class Visual: ShowColor(color) · ShowShape(shape, color) · Clear() · AddShape(shape, color)
                     · HighlightShape(index) · Mix(a, b, into) · Celebrate()        — all == by value
class ShapeOnScreen { String shape; String color; Rect rect; }
class SessionState { int beatIndex; List<ShapeOnScreen> shapesOnScreen; bool isSpeaking; bool completed; }
class SessionRunner {
  SessionRunner(List<Beat>, PlacementEngine, VoiceOut, {required int sessionSeed, required Size size,
                EdgeInsets insets = EdgeInsets.zero, void Function()? onCompleted});
  ValueListenable<SessionState> get state;   // tests use .value only
  void start(); void tap(); void voiceFinished();
  void resize(Size size, EdgeInsets insets); // (added) rotation: same seed, same count
  void dispose();                            // (added) cancels the idle re-invite timer
}
```
Values (colors, shapes) are the palette strings: `red|blue|yellow`, `circle|square|triangle`.
`onCompleted` fires once, when the `Celebrate` beat starts.

## phrases
```dart
enum PhraseStyle { number, shape, color, colorShape, numberShape, numberShapeColor, invite, reprompt, celebrate }
class PhraseRequest { const PhraseRequest(PhraseStyle style, {int? n, String? shape, String? color});
                      String get audioKey; == and hashCode by value }
class RenderedPhrase { String text; String audioKey; String assetPath; } // assets/audio/<lang>/<key>.m4a
class PhraseRenderError implements Exception                              // missing word or form
class PhraseRenderer { static Future<PhraseRenderer> load(String lang, AssetReader read);
                       RenderedPhrase render(PhraseRequest); }
class PhraseCatalog { PhraseCatalog(Palette); Set<PhraseRequest> enumerate(List<LessonDef>); }
```
A request carries only the fields its style uses (the shape intro is `PhraseRequest(shape, shape: s)` with no color), so equal lines have equal keys.

## layout
```dart
class PlacementEngine { const PlacementEngine();
  List<Rect> place(Size canvas, EdgeInsets insets, int count, Random rng, {Rect? region}); }
```

## audio
```dart
abstract interface class VoiceOut {
  Future<void> say(PhraseRequest line); // completes when the line has finished playing
  Future<void> stop();
}
```
The runner waits for `say` to complete before it treats the voice as finished.

## progress
```dart
abstract interface class Clock { DateTime now(); }
class ProgressDoc { ProgressDoc.empty(); ProgressDoc.fromJson(Map<String,dynamic>); Map<String,dynamic> toJson(); } // ADR §7 schema v1
abstract interface class ProgressStore { Future<ProgressDoc> load(); Future<void> save(ProgressDoc); }
class InMemoryProgressStore implements ProgressStore { InMemoryProgressStore([ProgressDoc? initial]); }
class JsonFileProgressStore implements ProgressStore { JsonFileProgressStore(File file); } // missing file = new install
class ActiveSession { String lessonId; LessonSetup setup; int sessionNumber; }             // (added) 1 or 2
class ProgressService {
  ProgressService(ProgressStore, Clock, {required LessonRepository lessons, required Random random});
  Future<String> currentLesson(); Future<ActiveSession> startSession();
  Future<void> completeSession(); Future<void> reset();
  Future<String> language(); Future<void> setLanguage(String lang);                       // (added)
}
```

## ui
```dart
class LessonScreen extends Widget {
  const LessonScreen({Key? key, required LessonRepository lessons, required ProgressService progress,
                      required VoiceOut voice, Random? random});
}
```
Keys: `lesson-canvas`, `shape-$i` (one widget per shape on screen), `parent-hotspot`, `reset-progress`.
The parent menu opens after a 3 s hold on `parent-hotspot`. A tap or a 1 s hold does not open it. Reset runs after a 3 s hold on `reset-progress`.
The screen reads system insets from `MediaQuery.padding`.

## Repository files the tests read
`assets/lessons/{catalog,palette,L1,L2}.json`, `assets/i18n/<lang>/{lexicon,templates}.json`,
`assets/audio/<lang>/*.m4a`, `pubspec.yaml`, `pubspec.lock`, `android/**`, `lib/**`.
