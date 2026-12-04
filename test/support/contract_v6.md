# Test contract v6: what the LIO-65 tests compile against

Source: ADR-003 rev 2 (`screens-v6-design` on LIO-61) with the CTO's "Final" table
(`design-review` on LIO-64). Where the ADR names a type but not its exact Dart shape,
the tests fix it below. Items marked **(added)** are not in the ADR; the CTO approves
them together with the tests (LIO-65 → next task). Ask Vera before changing any of it.

Tests import the v6 code through `test/support/liora_v6.dart`, which re-exports
`lib/{profiles/profiles, flow/flow, gate/gate, play/play, screens/screens, theme/theme, a11y/a11y}.dart`
plus everything in `test/support/liora.dart`. If the app organises files differently, only
`liora_v6.dart` changes.

## profiles (ADR §1, §6, §7)
```dart
enum Animal { cat, bear, rabbit, frog, fox, owl }
sealed class Birthday {}
final class FullDate extends Birthday { const FullDate(int year, int month, int day); int year, month, day; }
enum AgeBand { toddler, preschool, early }
AgeBand ageBandFor(Birthday b, DateTime today);                  // the ONLY age rule
AgeBand sharedBand(Iterable<ChildProfile> live, DateTime today); // youngest live child's band
double minTap(AgeBand b);                                        // 112 / 88 / 64
class ChildProfile { String id; Animal animal; String? nickname; Birthday birthday; String playLanguage;
                     String startLesson; bool needsDetails; bool migratedFromV1;
                     ChildProfile copyWith({Animal? animal, String? nickname, Birthday? birthday,
                                            String? playLanguage}); }              // (added) copyWith
class NewChild { NewChild({required Animal animal, String? nickname,
                           required Birthday birthday, required String playLanguage}); } // (added)
class ProfileLimitReached implements Exception {}                                     // (added) name
abstract interface class StoreFiles { … as ADR §6 … }   // writeAtomic = temp + flush + rename
class JsonFileProfileStore implements ProfileStore {
  JsonFileProfileStore(StoreFiles f, {required Clock clock, required Random random}); }
Map<String, dynamic> migrateV1toV2(Map<String, dynamic> json,
    {required String Function() newId, required DateTime now});
```
`ProfileStore` is exactly ADR §6. The file schema is ADR §1 (`schemaVersion: 2`,
`settings.{parentLanguage, sfxVolume, musicVolume, setup.{accountDone, accountVia, voicePacks}}`,
`profileOrder`, `profiles.<id>.{…, birthday: {y, m, d}, events: [{id, type, at, …}]}`).
A completed class is an event `{id, type: "classCompleted", lessonId, at}` (ADR §4).
Tests read the saved file directly, so these field names are part of the contract.

## play (ADR §4)
```dart
abstract interface class ChildPlay { … as ADR §4 … }
class StoreChildPlay implements ChildPlay {                                            // (added)
  StoreChildPlay(ProfileStore store, {required Clock clock}); }
class StickerMonth { Set<int> get days; }                     // (added) days of that month with a sticker
sealed class HomeState {}  final class Ready … ; final class Resting … { DateTime until; }
ProgressStatus progressStatusFor(int classesDone, int classesNeeded);
int minutesLeft(DateTime until, DateTime now);
```
Rest = 1 hour after the last `classCompleted` of that child. A sticker is earned by a completed
class on that day (in device local time).

## flow and setup (ADR §2)
```dart
abstract interface class AccountSetup { Future<SetupResult> start(); }
abstract interface class VoicePackInstaller { Future<SetupResult> install(String lang); }
class SetupResult { SetupResult.ok({String? via}); SetupResult.unavailable();          // (added) constructors
                    bool get ok; String? get via; }
class UnavailableAccountSetup implements AccountSetup { const UnavailableAccountSetup(); } // bound by lib/main.dart
// lib/dev/dev_setup_stub.dart, imported only by lib/main_dev.dart:
const devStubMarker = 'LIORA_DEV_STUB';
class DevSetupStub implements AccountSetup, VoicePackInstaller { const DevSetupStub(); } // (added) name
```

## gate (ADR §3)
`GateChallenge`, `GateWords`, `GateOutcome { pending, opened, newNumber }` as ADR §6.
`GateWords.load` reads `assets/i18n/<lang>/gate.json` **in the LIO-62 format**:
`gate.units.1–9`, `gate.tens.2–9` and the template `gate.join` (`{tens}` / `{unit}`).
The range is 21–99 without round tens (LIO-62 §4). (The ADR's `{min, max, words}` sketch predates
LIO-62; the LIO-62 file is the one that ships.)

## screens (added): the app root used by widget tests
```dart
abstract interface class ClipOut {                       // (added) plays one recorded clip
  Future<void> play(String clipId, {required String lang}); // completes when the clip ends
  Future<void> stop(); }
class LioraShell extends StatefulWidget {                // (added) the whole app below MaterialApp/WidgetsApp
  const LioraShell({required ProfileStore store, required Clock clock,
    required AccountSetup accountSetup, required VoicePackInstaller voicePacks,
    required ClipOut clips, required AssetReader assets, required String deviceLanguage,
    required Random random,
    required Widget Function(BuildContext context, String childId) lessonBuilder}); }
```
`lib/main.dart` and `lib/main_dev.dart` build `LioraShell` with the real implementations.
`lessonBuilder` opens the class (LIO-48) for that child.

**Clip ids** are the LIO-62 voice keys (`welcome.intro`, `welcome.say.<id>`, `welcome.offline`,
`picker.who`, `animal.<animal>`, `home.invite`, `home.start`, `home.rest`, `home.back`,
`gate.caption`) and `sfx.sleepy`. File: `assets/audio/<lang>/<clipId>.m4a`
(`assets/audio/sfx/sleepy.m4a` for the sound). `picker.tile` plays the clip `animal.<animal>`.

**Widget keys:** ADR §6 list, plus **(added)**: Birthday pickers
`birthday-day`, `birthday-month`, `birthday-year` (tap opens the list), options
`birthday-day-<d>`, `birthday-month-<m>` (1–12), `birthday-year-<yyyy>`.
`profile-edit-title` (the "Edit {name}" heading), `remove-sheet` (the confirm sheet).

**Semantics:** every tappable control is a semantics node with a tap action, so tests can
measure the touch area (LIO-41: the touch area, not the drawing). The ⚙ is a 40 × 40 node.

**Fonts (added):** the bundled families are registered as `Baloo 2`, `Nunito` and
`M PLUS Rounded 1c` (the names in tokens.css). A nickname with any character missing from the
JA subset is drawn in one text span whose `fontFamily` and `fontFamilyFallback` contain none of
the bundled families (the phone's own font draws the whole name).

## theme (ADR §5)
`LioraTokens`: one static const per tokens.css declaration (69), camelCase without the `--`
(`--surface-calm` → `surfaceCalm`, `--brush-2` → `brush2`, `--s1` → `s1`). Types:
colors → `Color`; px → `double` (1 px = 1 dp); shadows and lips → `List<BoxShadow>`;
gradients → `LinearGradient` with `begin`/`end` from the CSS angle;
cubic-bezier → `Cubic`; ms → `Duration`; font stacks → `List<String>` with every family of the
CSS stack in order (`ui-rounded`, `system-ui`, `sans-serif` included as written).
