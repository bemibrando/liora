# Test contract L0: what the LIO-47 tests compile against

Sources: the board-approved plan `l0-class-plan` (LIO-19), Eli's AC-L0-1 to AC-L0-9 (LIO-19),
`l0-engineering-plan` rev 2 (LIO-46), preview v6 **screen 7 · Lesson 0** and the
"Lesson 0 class look" section of `handoff-spec-v6` (LIO-17), Noa's `l0-language-status` (LIO-25)
and Ari's placeholder lengths (LIO-54). Nothing here is in an ADR yet, so everything is
**(added)**: the CTO approves it together with the tests (LIO-52). Ask Vera before changing any of it.

Tests import the L0 code through `test/support/liora_l0.dart`, which re-exports
`lib/class/class.dart` plus everything in `test/support/liora.dart`. If the app organises
files differently, only `liora_l0.dart` changes.

## Files the tests read
| File | Content |
|---|---|
| `assets/lessons/catalog.json` | `{"lessons": ["L0", "L1", "L2", …]}`: L0 first |
| `assets/lessons/L0.json` | `{"id": "L0", "sessions": 2, "steps": [ … 9 entries … ]}` |
| `assets/i18n/<lang>/l0.json` | flat map, voice key → line, for `en`, `pt-BR`, `ja` |
| `assets/audio/<lang>/<key>.m4a` | one clip per voice key per language |
| `assets/audio/sfx/<key>.m4a` | `music.open`, `sfx.celebration`, `music.close` (no words, shared) |

Voice keys (15): `col.red`, `shp.circle`, `cnt.n.1`–`cnt.n.3`, `tot.3`, `praise.01`–`praise.08`,
`cal.today`. **No `open.01` / `open.02`** (board plan; CTO note 1 on LIO-46).
`LessonRepository(read).load('L0')` returns a `LessonDef` with `id == 'L0'`, `sessions == 2`.

## class (lib/class/class.dart)
```dart
enum L0StepKind { music, color, shape, count, celebration, calendar }
enum Side { off, next, back, nothing }          // what a quick tap on that half does
class L0Step {
  int get number;            // 1–9
  L0StepKind get kind;
  String? get clip;          // the step's voice key: col.red | shp.circle | cal.today, else null
  Side get left; Side get right;
  int? get countTo;          // 3 on count steps, else null
}
class L0Lesson {
  static Future<L0Lesson> load(AssetReader read);   // reads assets/lessons/L0.json
  List<L0Step> get steps;
}

enum AgeBand { toddler, preschool, early }       // the same type as contract_v6 (one definition in lib)

abstract interface class ClipOut {               // the same interface as contract_v6
  Future<void> play(String clipId, {required String lang}); // completes when the clip ends
  Future<void> stop();                                      // stops every clip that is playing
}

class L0ClassScreen extends StatefulWidget {
  const L0ClassScreen({Key? key,
    required L0Lesson lesson, required ProgressService progress, required ClipOut clips,
    required String lang, required AgeBand band, required Clock clock,
    required Random random, required VoidCallback onHome});
}
```
- The screen starts at step 1 when it is first built. It never resumes a class.
- `onHome` is called once, about 2 s after the sticker is placed.
- `random` places the count circles. Same seed → same spots; new seed → new spots.

## progress (additions to the existing ProgressService)
```dart
class StepCounts { const StepCounts({int idleHelpCount = 0, int backTapCount = 0}); }
class ProgressService {
  … existing …
  Future<void> completeSession({DateTime? stickerDay, Map<int, StepCounts>? steps}); // (added) params
  Future<DateTime?> restUntil();      // (added) null = Start is free
}
```
- `completeSession` does **one** `ProgressStore.save`. That save holds the new
  `sessionsCompleted` **and** the new event (CTO: the class counts in the same write that places
  the sticker).
- Event fields: `{id, type: "sessionCompleted", lessonId, at, sticker, steps}`.
  `sticker` is `"YYYY-MM-DD"`; `steps` is `{"1": {"idleHelpCount": n, "backTapCount": n}, … "9": …}`.
  No other field, no personal data.
- Rest: Start is free 1 hour after the last completed class. If the device clock is set back,
  Start is never locked for more than 1 hour of clock time from the moment it is checked.
- `reset()` (the hidden reset) returns to L0 with nothing completed, no events and no rest.

## Widget keys (all **(added)**)
| Key | What |
|---|---|
| `l0-step-<n>` | root of the step on screen, exactly one at a time (n = 1–9) |
| `l0-shape-<i>` | each circle on the shape and count steps (the keyed widget's box is the circle) |
| `l0-card` | the white lesson card (shape and count steps) |
| `l0-arrow-left`, `l0-arrow-right` | the faint edge arrows (drawn only; not separate targets) |
| `l0-character` | the child's animal |
| `l0-help-glow` | the right-edge glow (help on steps 2, 3, 5, 6) |
| `l0-help-halo` | the sun halo on the next count spot (help on steps 4, 7) |
| `l0-today` | today's touch target on the calendar (the keyed widget's box is the touch area) |
| `l0-sticker` | the sticker once placed |
| `parent-icon` | the ⚙ (40 × 40), if the class shows it |

Side taps are quick taps on the left or right half of the screen. The arrows only show which
side works; the whole half is the touch area.

## Fixed numbers in the tests (from the approved sources, never from tokens.css)
Side-tap guard 0.6 s · help ~8 s (7–9 s accepted), ages 1.5–3: 10–12 s · opening 2–3 s ·
celebration ~3 s (2.5–4 s) · sticker to home ~2 s (1.5–3 s) · total hold ~1.5 s ·
today 112 × 112 · count circles 170 (tablet) / 130 (phone) · arrows 64 / 52 ·
band minimums 112 / 88 / 64, gap 24 · learn-red `#E8322E` · L0 neutral `#B9B0A4` ·
screens phone 390 × 844 and tablet 1024 × 768 · class ≤ 2 min at normal pace.
