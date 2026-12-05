# Liora

A free, ad-free learning app for children aged 1.5 to 8, in Brazilian Portuguese, English and Japanese. Android first, iOS later.

Built for children who can't read yet: voice first, big tap targets, no timers, no lives, no failure screens. It works fully offline, all voice clips are bundled in the app, and it has no ads, analytics, tracking or network access, and collects no personal data.

Lessons are data files in `assets/`, so new lessons need no new code ([content format](docs/content-format.md)). Every child starts with Lesson 0 (9 steps: red, a circle, count to 3, twice; a celebration and a sticker calendar), then Lessons 1 and 2. Design decisions are in [`docs/adr`](docs/adr).

The home screen is a temporary plain Start until the v6 child home is built. Hold its top-left corner for 3 s to open the parent menu (language, hold-to-reset), for example to replay Lesson 0 without the 1-hour rest.

## Build

Needs the Flutter SDK (Dart 3.14 or newer) and the Android SDK.

```sh
flutter pub get
flutter build apk --debug      # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release    # build/app/outputs/flutter-apk/app-release.apk
```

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
