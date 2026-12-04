# CI

**Flutter version: 3.50.1** (Dart 3.14). CI and local development use Flutter 3.50.1 and must change together: this file and `FLUTTER_VERSION` in `.github/workflows/ci.yml`.

The workflow (`.github/workflows/ci.yml`, owner: Oto) runs on every push and pull request:

| Job | Steps |
|---|---|
| Analyze and test | `flutter analyze`; `flutter test`; Y3 step (`TZ=America/Sao_Paulo LIORA_Y3_FIXED_TZ=1`, test name from `y3PlainName` in `test/support/v8.dart`, LIO-93); time-zone step (`TZ=Asia/Tokyo flutter test test/play/play_rules_test.dart`, LIO-97) |
| Release build has no dev stub | `tool/check_no_dev_stub.sh` (builds the release APK from `lib/main.dart` and its `lib/main_dev.dart` positive control) |

No secrets and no signing in CI. It is not a required check yet: the v6 and v8 tests fail until the v6 app code lands.
