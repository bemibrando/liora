# Testing Liora

Only Vera writes or changes tests. If a test looks wrong, raise it with Vera and the CTO; do not edit it.

## Run
```sh
flutter test                                    # whole suite, no device needed
flutter test test/phrases                       # one area
flutter build apk --release && LIORA_RELEASE_BUILT=1 flutter test test/release   # before every delivery
```
Tests read assets from the repo, so run them from the repo root.

## Layout
| Folder | What it checks |
|---|---|
| `test/engine` | lesson files, setup choice, compiled script, the session state machine (taps, voice, rounds, completion) |
| `test/phrases` | exact wording in pt-BR/en/ja, audio keys, every phrase has text + clip in all 3 languages |
| `test/layout` | shape placement: no overlap, safe margins, sizes, phone/tablet, both orientations |
| `test/progress` | 2-session progression, L2 differs from L1, restart, reset, saved language |
| `test/ui` | `LessonScreen` end to end: tap anywhere, rotation, no idle timeout, parental gate |
| `test/release` | no network permission, dependency allowlist, no ads/analytics, no network code |
| `test/support` | fakes (voice, clock), a session driver, the single import file |

The exact interfaces are in [test-contract.md](test-contract.md).

## Fakes
- `FakeVoiceOut` records each line. A line keeps playing until the test calls `finish()`, and a line that starts while another is playing counts as an overlap.
- `FakeClock` sets the time, so tests can show that days never matter.
- `driveSession` plays a whole session like a child would. With `chaos`, it also taps at random while a line is playing.

## Adding a dependency
`test/release/offline_and_privacy_test.dart` holds the allowlist. A new package needs an ADR note and a request to Vera.
