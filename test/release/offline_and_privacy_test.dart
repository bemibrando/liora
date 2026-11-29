import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Direct runtime dependencies allowed by ADR-001 §9. Adding one needs an
/// ADR note and a change here (ask Vera).
const allowedDependencies = {
  'flutter',
  'material_ui', // Flutter's own Material library (moved out of the SDK in 3.47)
  'just_audio',
  'audio_session',
  'path_provider',
  'meta',
  'collection',
};

/// Package names (or name parts between underscores) that must never appear
/// anywhere in pubspec.lock.
final forbiddenPackages = RegExp(
    r'(^|_)(firebase|sentry|crashlytics|analytics|admob|ads|facebook|amplitude|'
    r'mixpanel|appsflyer|adjust|segment|onesignal|bugsnag|datadog|newrelic|'
    r'instabug|applovin|ironsource|tracking)(_|$)|^google_fonts$');

const networkPermissions = [
  'android.permission.INTERNET',
  'android.permission.ACCESS_NETWORK_STATE',
  'android.permission.ACCESS_WIFI_STATE',
  'com.google.android.gms.permission.AD_ID',
];

/// Top-level keys of a YAML block such as `dependencies:` or `packages:`.
Set<String> yamlBlockKeys(String yaml, String block) {
  final out = <String>{};
  var inside = false;
  for (final line in yaml.split('\n')) {
    if (RegExp(r'^\S').hasMatch(line)) inside = line.startsWith('$block:');
    final m = RegExp(r'^  ([A-Za-z0-9_]+):').firstMatch(line);
    if (inside && m != null) out.add(m.group(1)!);
  }
  return out;
}

Iterable<String> usesPermissionTags(String xml) =>
    RegExp(r'<uses-permission[^>]*>').allMatches(xml).map((m) => m.group(0)!);

void main() {
  test('main AndroidManifest: no network or ad-id permission, and INTERNET is '
      'explicitly removed for plugins', () {
    final xml = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    for (final tag in usesPermissionTags(xml)) {
      for (final p in networkPermissions) {
        if (tag.contains('"$p"')) {
          expect(tag, contains('tools:node="remove"'), reason: tag);
        }
      }
    }
    expect(
        usesPermissionTags(xml).any((t) =>
            t.contains('"android.permission.INTERNET"') &&
            t.contains('tools:node="remove"')),
        isTrue);
  });

  test('merged release manifest has no network permission', () {
    final built = Directory('build/app/intermediates')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) =>
            f.path.contains('merged_manifest') &&
            f.path.contains('release') &&
            f.path.endsWith('AndroidManifest.xml'))
        .toList();
    expect(built, isNotEmpty, reason: 'run flutter build apk --release first');
    for (final f in built) {
      final tags = usesPermissionTags(f.readAsStringSync());
      for (final p in networkPermissions) {
        expect(tags.where((t) => t.contains('"$p"')), isEmpty, reason: f.path);
      }
    }
  },
      skip: Platform.environment['LIORA_RELEASE_BUILT'] == '1'
          ? false
          : 'needs a release build; CI and the pre-delivery check set '
              'LIORA_RELEASE_BUILT=1 after flutter build apk --release');

  test('only allowlisted direct dependencies', () {
    final deps = yamlBlockKeys(File('pubspec.yaml').readAsStringSync(), 'dependencies');
    expect(deps.difference(allowedDependencies), isEmpty);
  });

  test('no analytics, ads, crash-reporting or font-download package, '
      'even indirectly', () {
    final pkgs = yamlBlockKeys(File('pubspec.lock').readAsStringSync(), 'packages');
    expect(pkgs, isNotEmpty);
    expect(pkgs.where(forbiddenPackages.hasMatch), isEmpty);
  });

  test('no Firebase, Play Services ads/analytics or google-services in Gradle',
      () {
    final gradle = Directory('android')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => RegExp(r'\.gradle(\.kts)?$').hasMatch(f.path));
    for (final f in gradle) {
      final text = f.readAsStringSync().toLowerCase();
      for (final bad in [
        'firebase', 'google-services', 'play-services-ads', 'analytics',
        'crashlytics', 'play-services-measurement',
      ]) {
        expect(text.contains(bad), isFalse, reason: '${f.path} mentions $bad');
      }
    }
    expect(File('android/app/google-services.json').existsSync(), isFalse);
  });

  test('app code uses no network APIs and plays only bundled audio', () {
    final banned = RegExp(r'HttpClient|\bSocket\b|RawSocket|WebSocket|HttpServer|'
        r"package:http/|package:dio/|NetworkAssetBundle|Image\.network|"
        r'\.setUrl\(|AudioSource\.uri\(');
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
