# ADR-002: Implementation choices for Lessons 1–2 (LIO-5)

**Status:** accepted for the L1–L2 build, open points flagged for the CTO · **Author:** Ada · **Date:** 2026-11-29
**Context:** ADR-001 (LIO-3) set the architecture. Building L1–L2 against Vera's tests (LIO-4) needed a few smaller decisions. They are listed here so they can be reviewed and changed later.

## 1. Script shape of a counting round
Each `count` step compiles to: `Clear` (skipped if the screen is already clear), then an **invite** line ("Tap the screen!") that waits for a tap, then one `AddShape` beat per number. Each `AddShape` beat waits for a tap except the last one, which moves on as soon as its line ends. So after "three red circles" the screen clears and the next round's invite plays.
- *Why:* every round starts from a clear screen with a spoken invitation, and the child never has to tap to "dismiss" a full round.
- *Rejected:* a short silent pause before clearing. It would need a timer inside the runner, and the pure-Dart tests have no clock.

## 2. Defaults for ADR-001's open questions 1 and 2 (still open for the CTO)
- Taps while a line is playing are **dropped**, with a soft ripple where the finger touched. They are never queued.
- No tap for **8 s** → gentle re-invite ("Tap anywhere!"), then every **15 s**, at most **3 times**, then silence until a tap. All three values are constructor parameters of `SessionRunner`.

## 3. Pause, resume and "session ends"
- The app going to the background, or the parent menu opening, **pauses** the runner. The voice stops, re-invites stop and taps are ignored. On resume the interrupted line is **said again from the start**, so no word is lost.
- After the celebration the screen rests. The **next session starts the next time the app is opened or brought back to the front**. A finished session is never replayed by accident.
- *Product question for the CTO:* after L2's second session there is no L3 yet. For now the app **plays L2 again** with the same setup. This keeps a child from seeing an empty screen.

## 4. Language
- First launch follows the phone's language (pt → pt-BR, ja → ja, otherwise en) until a parent picks one in the hidden menu. The choice is saved in `progress.json`.
- Changing the language **restarts the current session** in the new language, with the same lesson and setup. An unfinished session never counts, so nothing is lost and no session mixes two languages.
- Parent-menu labels live in `assets/i18n/<lang>/ui.json`. Language names are written in their own language.

## 5. Celebration sound
`JustAudioVoiceOut` plays a short synthesized jingle (`assets/audio/sfx/celebrate.m4a`) and then the spoken "Hooray!" line **on the same player, one after the other**. This replaces ADR-001's separate sound-effect player for now: fewer moving parts, and overlap is impossible by construction.

## 6. Small interface additions (beyond the test contract)
All are additive; the tested signatures are unchanged.
- `LessonRepository.read` (the asset reader) is public, so the UI can read `ui.json`.
- `SessionRunner.pause()` / `resume()`; `SessionState.intro` (color or shape being introduced) and `waitingForTap`.
- `LessonScreen.onLanguageChanged`, so the app can switch the voice clips.
- `ProgressService(defaultLanguage:)`, `SystemClock`.

## 7. Placeholder voice pipeline in practice
Kokoro-82M with `pyopenjtalk-plus` (prebuilt wheels; plain `pyopenjtalk` needs a C compiler) and `unidic-lite` (the full `unidic` is a 526 MB download and is not needed for kana text). espeak-ng ignores data paths longer than about 160 characters, so `generate.py` points it at a short symlink. The speaking rate is 0.85 (slower for small children). The result is 48 clips per language, 1.6 MB in total. See `tool/voice/README.md`.

## 8. Android build and privacy
- The main manifest removes `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE` and `AD_ID` with `tools:node="remove"`.
- `allowBackup="false"`: progress never goes to cloud backup.
- Application id `app.liora`, label "Liora".
- Immersive full screen, so little fingers do not hit the system bars. Both orientations are allowed.
- Test APKs are signed with a dedicated **test key kept outside the repo** (`android/key.properties`, git-ignored), so a new APK installs over the old one and keeps progress. A real Play Store key is a separate decision for later.
- No Material library. The app uses `WidgetsApp` and plain widgets, so it does not depend on `material_ui`.
