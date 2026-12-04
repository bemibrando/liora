import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// LIO-65 item 8 (ADR-003 rev 2 §2, must-change 3): the debug-only stub for
/// sign-up and the voice pack is not in release builds.
/// (a) here: nothing reachable from lib/main.dart imports lib/dev/, with a
///     positive control from lib/main_dev.dart; the marker is only in lib/dev.
/// (b) in test/screens/welcome_test.dart: the marker is saved as accountVia.
/// (c) tool/check_no_dev_stub.sh: the built binaries, with a positive control.
/// No network permission in release builds stays covered by
/// test/release/offline_and_privacy_test.dart (unchanged).
const marker = 'LIORA_DEV_STUB';

final _directive = RegExp(r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''', multiLine: true);

/// Every lib/ file reachable from [entry] through import, export and part.
Set<String> reachableFrom(String entry) {
  final seen = <String>{};
  final todo = [File(entry).absolute.path];
  final lib = Directory('lib').absolute.path;
  while (todo.isNotEmpty) {
    final path = todo.removeLast();
    if (!seen.add(path)) continue;
    final f = File(path);
    if (!f.existsSync()) continue;
    for (final m in _directive.allMatches(f.readAsStringSync())) {
      final uri = m.group(1)!;
      String? target;
      if (uri.startsWith('package:liora/')) {
        target = '$lib/${uri.substring('package:liora/'.length)}';
      } else if (!uri.contains(':')) {
        target = File(path).parent.uri.resolve(uri).toFilePath();
      }
      if (target != null) todo.add(File(target).absolute.path);
    }
  }
  return {for (final p in seen) p.replaceAll(r'\', '/')};
}

bool inDev(String path) => path.contains('/lib/dev/');

void main() {
  test('both entry points exist, and the stub lives in lib/dev/', () {
    expect(File('lib/main.dart').existsSync(), isTrue);
    expect(File('lib/main_dev.dart').existsSync(), isTrue);
    expect(File('lib/dev/dev_setup_stub.dart').existsSync(), isTrue);
  });

  test('positive control: lib/main_dev.dart reaches lib/dev/ (the check can see it)', () {
    expect(reachableFrom('lib/main_dev.dart').where(inDev), isNotEmpty);
  });

  test('nothing reachable from lib/main.dart is in lib/dev/', () {
    final reached = reachableFrom('lib/main.dart');
    expect(reached.length, greaterThan(3), reason: 'the walk really follows imports');
    expect(reached.where(inDev), isEmpty);
  });

  test('lib/main.dart binds UnavailableAccountSetup (stops on Welcome offline)', () {
    final src = File('lib/main.dart').readAsStringSync();
    expect(src.contains('UnavailableAccountSetup'), isTrue);
    expect(src.contains('DevSetupStub'), isFalse);
  });

  test('the marker string appears nowhere in lib/ outside lib/dev/', () {
    final hits = <String>[];
    var inDevCount = 0;
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final p = f.path.replaceAll(r'\', '/');
      if (!f.readAsStringSync().contains(marker)) continue;
      if (p.contains('lib/dev/')) {
        inDevCount++;
      } else {
        hits.add(p);
      }
    }
    expect(hits, isEmpty);
    expect(inDevCount, greaterThan(0), reason: 'positive control: the stub defines the marker');
  });

  test('the binary check script is in the repo and runs both builds', () {
    final s = File('tool/check_no_dev_stub.sh').readAsStringSync();
    expect(s.contains('build lib/main_dev.dart dev'), isTrue);
    expect(s.contains('build lib/main.dart release'), isTrue);
    expect(s.contains(marker), isTrue);
  });
}
