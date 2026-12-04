import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

/// "Restart" = a new store and service on the same file, as after the app
/// is closed and opened again.
void main() {
  final repo = LessonRepository(readAssetFile);
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('liora_progress_');
    file = File('${dir.path}/progress.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  ProgressService open({int seed = 1}) => ProgressService(
      JsonFileProgressStore(file), FakeClock(),
      lessons: repo, random: Random(seed));

  // LIO-47: L0 comes first now. The L1/L2 restart tests start from a saved file
  // where L0 is done.
  void saveL0Done() => file.writeAsStringSync(jsonEncode({
        'schemaVersion': 1,
        'deviceId': '00000000000000000000000000000005',
        'settings': <String, dynamic>{},
        'profiles': {
          'default': {
            'lessons': {
              'L0': {'setup': <String, dynamic>{}, 'setupSeed': 0, 'sessionsCompleted': 2},
            },
            'events': <Object>[],
          },
        },
      }));

  test('first launch with no file starts at L0', () async {
    expect(await open().currentLesson(), 'L0');
  });

  test('progress and setup survive restarts: L1, restart, L1, restart, L2',
      () async {
    saveL0Done();
    final a = open(seed: 1);
    final s1 = await a.startSession();
    await a.completeSession();

    final b = open(seed: 2); // different randomness must not change the setup
    expect(await b.currentLesson(), 'L1');
    final s2 = await b.startSession();
    expect(s2.sessionNumber, 2);
    expect(s2.setup, s1.setup);
    await b.completeSession();

    final c = open(seed: 3);
    expect(await c.currentLesson(), 'L2');
  });

  test('a setup chosen before an unfinished session survives a restart',
      () async {
    saveL0Done();
    final s1 = await open(seed: 1).startSession();
    final s2 = await open(seed: 2).startSession();
    expect((s2.lessonId, s2.sessionNumber), ('L1', 1));
    expect(s2.setup, s1.setup);
  });

  test('reset survives a restart', () async {
    saveL0Done();
    final a = open();
    for (var i = 0; i < 2; i++) {
      await a.startSession();
      await a.completeSession();
    }
    await a.reset();
    expect(await open().currentLesson(), 'L0');
  });

  test('language survives a restart', () async {
    await open().setLanguage('pt-BR');
    expect(await open().language(), 'pt-BR');
  });

  test('the file is schema v1 JSON and no temp files are left behind',
      () async {
    saveL0Done();
    final a = open();
    await a.startSession();
    await a.completeSession();
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(json['schemaVersion'], 1);
    expect(json['profiles']['default']['lessons']['L1']['sessionsCompleted'], 1);
    expect(dir.listSync().map((e) => e.uri.pathSegments.last), ['progress.json']);
  });

  test('a saved doc loads back identically', () async {
    final store = JsonFileProgressStore(file);
    final a = open();
    await a.startSession();
    await a.completeSession();
    final first = (await store.load()).toJson();
    await JsonFileProgressStore(file).save(await store.load());
    expect((await JsonFileProgressStore(file).load()).toJson(), first);
  });
}
