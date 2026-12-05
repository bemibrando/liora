# Testing Liora

Only Vera writes or changes tests. If a test looks wrong, raise it with Vera and the CTO; do not edit it.

## Run
```sh
flutter test                                    # whole suite, no device needed
flutter test test/phrases                       # one area
flutter build apk --release && LIORA_RELEASE_BUILT=1 flutter test test/release   # before every delivery
```
Tests read assets from the repo, so run them from the repo root.

### Extra steps for the v6 screens (each a separate command, never started from inside a test)
```sh
# Y3 (CTO, LIO-93): the birthday year list uses the device's local date. The name is the
# constant y3PlainName in test/support/v8.dart.
TZ=America/Sao_Paulo LIORA_Y3_FIXED_TZ=1 flutter test test/screens/age_note_test.dart \
  --plain-name "Y3 screen: year list at 31 Dec 23:30 local starts at that year"

# The 7-day count and stickers use local calendar days; a UTC machine can't show a
# local-date bug (CTO, LIO-97).
TZ=Asia/Tokyo flutter test test/play/play_rules_test.dart

# No dev stub in store builds (ADR-003 §2): builds lib/main_dev.dart and lib/main.dart
# with the same release flags and searches every lib/*/libapp.so for LIORA_DEV_STUB.
# The marker must be found in the dev build (positive control) and not in the release build.
# Needs the Android SDK (ANDROID_HOME) like any APK build. The script isn't marked
# executable in git, so start it with bash.
bash tool/check_no_dev_stub.sh
```

## Layout
| Folder | What it checks |
|---|---|
| `test/engine` | lesson files, setup choice, compiled script, the session state machine (taps, voice, rounds, completion) |
| `test/phrases` | exact wording in pt-BR/en/ja, audio keys, every phrase has text + clip in all 3 languages |
| `test/layout` | shape placement: no overlap, safe margins, sizes, phone/tablet, both orientations |
| `test/progress` | 2-session progression, L2 differs from L1, restart, reset, saved language |
| `test/ui` | `LessonScreen` end to end: tap anywhere, rotation, no idle timeout, the old LIO-7 gate is gone |
| `test/release` | no network permission, dependency allowlist, no ads/analytics, no network code, no dev stub reachable from `lib/main.dart` |
| `test/profiles` | v6 profile store: schema v2, crash-safe v1 migration and backup, remove and wipe, age bands, the v8 age-note rules and year list |
| `test/play` | rest after a class, met/practised, stickers and the last-7-days count by local calendar day |
| `test/gate` | the gate number in words (LIO-62 format), never the same twice, no lockout |
| `test/theme` | `LioraTokens` equals every value in tokens.css v2 |
| `test/i18n` | the v6 text keys and clips in all 3 languages, and the JA font subset covers the JA text |
| `test/screens` | the v6 screens through `LioraShell`: welcome and offline, add child, picker, home and rest, gate, parent area, the v8 age note, tap sizes by band, reduce motion, nothing unbuilt |
| `test/support` | fakes (voice, clock, clips, store files), a session driver, the single import files |

The exact interfaces are in [test-contract.md](test-contract.md) (lesson engine) and
[`test/support/contract_v6.md`](../test/support/contract_v6.md) (v6 screens).

## Fakes
- `FakeVoiceOut` records each line. A line keeps playing until the test calls `finish()`, and a line that starts while another is playing counts as an overlap.
- `FakeClock` sets the time, so tests can show that days never matter.
- `driveSession` plays a whole session like a child would. With `chaos`, it also taps at random while a line is playing.
- `FakeClipOut` (v6) records each clip id and language; a clip plays until the test finishes it.
- `FakeStoreFiles` (v6) is an in-memory folder that can "crash" before or after any write, to test the migration.

## Adding a dependency
`test/release/offline_and_privacy_test.dart` holds the allowlist. A new package needs an ADR note and a request to Vera.
