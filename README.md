# Liora

A free, ad-free learning app for children aged 1.5 to 8, in Brazilian Portuguese, English and Japanese. Android first, iOS later.

Built for children who can't read yet: voice first, big tap targets, no timers, no lives, no failure screens. It works fully offline, all voice clips are bundled in the app, and it has no ads, analytics, tracking or network access, and collects no personal data.

Lessons are data files in `assets/`, so new lessons need no new code. This version contains Lessons 1 and 2. Design decisions are in [`docs/adr`](docs/adr).

## Build

Needs the Flutter SDK (Dart 3.14 or newer) and the Android SDK.

```sh
flutter pub get
flutter build apk --debug      # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release    # build/app/outputs/flutter-apk/app-release.apk
```

There are two entry points (ADR-003 §2):

- `lib/main.dart` is the store build. Phase 1 has no account backend, so it stops on Welcome's "No internet" screen.
- `lib/main_dev.dart` is for internal test builds only. A stand-in for the account and voice pack lets testers reach every phase 1 screen. Build it with `flutter build apk --release -t lib/main_dev.dart`, and never upload it to a store. `tool/check_no_dev_stub.sh` checks that the stand-in isn't in `main.dart` builds.

The screens outside the class are in `lib/screens` (the app root is `LioraShell`); every word they show comes from `assets/i18n/<lang>/{screens,voice,gate}.json`.

Release builds are signed with a key from `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). That file and keystores are never committed. Without it, the release build uses the debug key.

## Run the tests

Run from the repo root:

```sh
flutter test                                                              # whole suite, no device needed
flutter build apk --release && LIORA_RELEASE_BUILT=1 flutter test test/release   # before every delivery
```

See [`docs/testing.md`](docs/testing.md) for the layout. Only Vera (QA) writes or changes tests.

## Regenerate the voice clips

The clips in `assets/audio/<lang>/` are placeholders made with the free, offline Kokoro-82M voice model. After changing any phrase:

```sh
dart run tool/export_phrases.dart          # build/phrases.json
.voice/bin/python tool/voice/generate.py   # only missing or changed clips
flutter test test/phrases                  # every phrase has text + clip in all 3 languages
```

One-time Python setup and details are in [`tool/voice/README.md`](tool/voice/README.md).
