import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Migration v1 → v2 is crash-safe and runs once (ADR-003 rev 2 §1,
/// must-change 2: cases M1–M6), and the v1 backup is deleted with the
/// child's data (must-change 1: cases R1–R4; Lex's data register, LIO-74).
///
/// A "crash" is a [SimulatedCrash] thrown by [FakeStoreFiles] at the chosen
/// write or delete; a "reload" is a new store on the same files (the app
/// started again).
void main() {
  final v1Bytes = encodeJson(v1Doc());

  FakeStoreFiles v1Files() => FakeStoreFiles({progressFile: List.of(v1Bytes)});

  Map<String, dynamic> profilesOf(FakeStoreFiles f) =>
      f.json(progressFile)['profiles'] as Map<String, dynamic>;

  List<Map<String, dynamic>> migratedProfiles(FakeStoreFiles f) => [
        for (final p in profilesOf(f).values)
          if ((p as Map<String, dynamic>)['migratedFromV1'] == true) p,
      ];

  /// The checks every crash case ends with, after a clean reload.
  Future<void> expectOneLosslessMigration(FakeStoreFiles f) async {
    final store = openStore(f);
    await store.list();
    expect(f.json(progressFile)['schemaVersion'], 2);
    final migrated = migratedProfiles(f);
    expect(migrated, hasLength(1), reason: 'never a second migrated profile');
    final p = migrated.single;
    expect(p['needsDetails'], isTrue);
    final v1 = v1Doc()['profiles']['default'] as Map<String, dynamic>;
    expect(p['lessons'], v1['lessons'], reason: 'every v1 lesson, unchanged');
    final ids = [for (final e in p['events'] as List) (e as Map)['id']];
    expect(ids, containsAll(v1EventIds));
    expect(p['events'], hasLength((v1['events'] as List).length));
    expect(f.files.keys.where((k) => k.endsWith('.tmp')), isEmpty,
        reason: 'leftover temp files are deleted on load');
  }

  group('M1–M4: a crash at any step re-runs safely', () {
    test('M1 crash while writing the backup: v1 intact, then one migration', () async {
      final f = v1Files()
        ..crashBefore = (op, name) => op == FileOp.writeAtomic && name == backupFile;
      await crashes(() => openStore(f).list());
      expect(f.files[progressFile], v1Bytes, reason: 'progress.json is still the whole v1');
      await expectOneLosslessMigration(f);
    });

    test('M2 crash after the backup, before the v2 write: backup kept, one migration',
        () async {
      final f = v1Files()..crashAfterWrite = (name) => name == backupFile;
      await crashes(() => openStore(f).list());
      expect(f.files[progressFile], v1Bytes);
      expect(f.files[backupFile], v1Bytes, reason: 'the backup holds the v1 bytes unchanged');
      await expectOneLosslessMigration(f);
      expect(f.files[backupFile], v1Bytes, reason: 'the backup is kept after migration');
    });

    test('M3 crash during the v2 temp write: progress.json still v1, temp deleted',
        () async {
      final f = v1Files()
        ..crashBefore = (op, name) => op == FileOp.writeAtomic && name == progressFile;
      await crashes(() => openStore(f).list());
      expect(f.files[progressFile], v1Bytes, reason: 'v1 is gone only at the rename');
      expect(f.files.containsKey('$progressFile.tmp'), isTrue, reason: 'test set-up');
      await expectOneLosslessMigration(f);
    });

    test('M4 crash right after the rename: reload sees v2 and does not migrate again',
        () async {
      final f = v1Files()..crashAfterWrite = (name) => name == progressFile;
      await crashes(() => openStore(f).list());
      expect(f.json(progressFile)['schemaVersion'], 2);
      final v2Bytes = List.of(f.files[progressFile]!);
      final writesBefore = f.writesTo(progressFile);

      await openStore(f).list();
      expect(f.writesTo(progressFile), writesBefore, reason: 'a load never writes a v2 file');
      expect(f.files[progressFile], v2Bytes);
      expect(migratedProfiles(f), hasLength(1));
    });

    test('a crash at each write and each delete of a first start, one at a time', () async {
      // Record the operations of a clean first start, then crash at each one.
      final clean = v1Files();
      await openStore(clean).list();
      final ops = [
        for (final e in clean.log)
          if (e.$1 == FileOp.writeAtomic || e.$1 == FileOp.delete) e,
      ];
      expect(ops, isNotEmpty);
      for (var i = 0; i < ops.length; i++) {
        final f = v1Files();
        var seen = -1;
        f.crashBefore = (op, name) {
          if (op != FileOp.writeAtomic && op != FileOp.delete) return false;
          seen++;
          return seen == i;
        };
        await crashes(() => openStore(f).list());
        await expectOneLosslessMigration(f);
      }
    });
  });

  group('M5: a v2 file is left alone', () {
    test('loading a v2 file twice never writes it', () async {
      final doc = v2Doc(kidsOf(2));
      final bytes = encodeJson(doc);
      final f = FakeStoreFiles({progressFile: List.of(bytes)});
      await openStore(f).list();
      await openStore(f).list();
      expect(f.writesTo(progressFile), 0);
      expect(f.files[progressFile], bytes);
    });

    test('a leftover temp file (a save that never reached its rename) is deleted on load, '
        'and progress.json is not written', () async {
      final bytes = encodeJson(v2Doc(kidsOf(2)));
      final f = FakeStoreFiles({
        progressFile: List.of(bytes),
        '$progressFile.tmp': utf8.encode('{"partial":'),
        '$backupFile.tmp': utf8.encode('{"partial":'),
      });
      expect(await openStore(f).list(), hasLength(2));
      expect(f.files.containsKey('$progressFile.tmp'), isFalse);
      expect(f.files.containsKey('$backupFile.tmp'), isFalse);
      expect(f.files[progressFile], bytes);
      expect(f.writesTo(progressFile), 0);
    });

    test('migrateV1toV2 returns a v2 document unchanged', () {
      final doc = v2Doc(kidsOf(3));
      final out = migrateV1toV2(jsonDecode(jsonEncode(doc)) as Map<String, dynamic>,
          newId: () => fail('no new id for a v2 file'), now: v6Now);
      expect(out, doc);
    });

    test('an unknown higher version is untouched (no write, no backup)', () async {
      // Control: the store reads a v2 file (so "untouched" is not vacuous).
      expect(await openStore(FakeStoreFiles({progressFile: encodeJson(v2Doc(kidsOf(1)))})).list(),
          hasLength(1));
      final doc = v2Doc(kidsOf(1))..['schemaVersion'] = 3;
      final bytes = encodeJson(doc);
      final f = FakeStoreFiles({progressFile: List.of(bytes)});
      try {
        await openStore(f).list(); // it may refuse to read it; it must not change it
      } catch (_) {}
      expect(f.files[progressFile], bytes);
      expect(f.writesTo(progressFile), 0);
      expect(f.files.containsKey(backupFile), isFalse);
    });
  });

  group('M6: lossless', () {
    var n = 0;
    String newId() => 'feed${(n++).toString().padLeft(28, '0')}';

    test('every v1 lesson and event (ids included) is in the migrated profile', () {
      final out = migrateV1toV2(v1Doc(), newId: newId, now: v6Now);
      expect(out['schemaVersion'], 2);
      final profiles = (out['profiles'] as Map).values.toList();
      expect(profiles, hasLength(1));
      final p = profiles.single as Map;
      expect(p['migratedFromV1'], isTrue);
      expect(p['needsDetails'], isTrue);
      final v1 = v1Doc()['profiles']['default'] as Map;
      expect(p['lessons'], v1['lessons']);

      final events = [for (final e in p['events'] as List) e as Map];
      final v1Events = v1['events'] as List;
      expect(events, hasLength(v1Events.length));
      for (var i = 0; i < v1Events.length; i++) {
        final before = Map.of(v1Events[i] as Map);
        final after = Map.of(events[i]);
        if (before['id'] == null) {
          expect(after['id'], isA<String>());
          expect((after['id'] as String), isNotEmpty);
          expect(v1EventIds, isNot(contains(after['id'])));
          after.remove('id');
        }
        expect(after, before, reason: 'event $i is unchanged apart from a new id');
      }
      expect(p['profileUnknown'], 'keep-me-too', reason: 'unknown fields are kept');
      expect(out['topLevelUnknown'], {'nested': [1, 2, 3]});
      expect((out['settings'] as Map)['v1OnlySetting'], 'keep-me');
      expect(out['deviceId'], v1DeviceId);
    });

    test('play and parent language come from the v1 language', () {
      final out = migrateV1toV2(v1Doc(language: 'ja'), newId: newId, now: v6Now);
      expect((out['settings'] as Map)['parentLanguage'], 'ja');
      final p = (out['profiles'] as Map).values.single as Map;
      expect(p['playLanguage'], 'ja');
    });

    test('an event without an id gets one, once: a second run keeps it', () async {
      final f = v1Files();
      await openStore(f).list();
      String? idOf(FakeStoreFiles f) {
        final events = migratedProfiles(f).single['events'] as List;
        return (events.firstWhere((e) => (e as Map)['marker'] == 'no-id-event') as Map)['id']
            as String?;
      }

      final first = idOf(f);
      expect(first, isNotNull);
      await openStore(f).list();
      expect(idOf(f), first);
    });
  });

  group('the v1 backup lives only as long as the migrated child (R1–R4)', () {
    /// v1 migrated, then the parent fills in the first child.
    Future<(FakeStoreFiles, String)> migratedAndFilled() async {
      final f = v1Files();
      final store = openStore(f);
      final p = await store.add(NewChild(
          animal: Animal.cat, nickname: 'Bia', birthday: FullDate(2024, 3, 14), playLanguage: 'pt-BR'));
      expect(p.migratedFromV1, isTrue, reason: 'add fills the migrated profile first');
      expect(f.files.containsKey(backupFile), isTrue, reason: 'set-up: backup exists');
      return (f, p.id);
    }

    bool anyV1Trace(FakeStoreFiles f) {
      for (final bytes in f.files.values) {
        final s = utf8.decode(bytes, allowMalformed: true);
        if (v1EventIds.any(s.contains) ||
            s.contains('futureLessonField') ||
            s.contains('keep-me-too') ||
            s.contains('no-id-event')) {
          return true;
        }
      }
      return false;
    }

    test('the backup is kept while the migrated profile waits for details', () async {
      final f = v1Files();
      await openStore(f).list();
      await openStore(f).list();
      expect(f.files[backupFile], v1Bytes);
    });

    test('R1 removing the migrated child deletes the backup: no v1 data anywhere',
        () async {
      final (f, id) = await migratedAndFilled();
      await openStore(f).remove(id);
      expect(f.files.containsKey(backupFile), isFalse);
      expect(anyV1Trace(f), isFalse, reason: 'files: ${f.files.keys}');
    });

    test('R2 crash between the tombstone and the delete: backup gone after reload',
        () async {
      final (f, id) = await migratedAndFilled();
      f.crashBefore = (op, name) => op == FileOp.delete && name == backupFile;
      await crashes(() => openStore(f).remove(id));
      expect(f.files.containsKey(backupFile), isTrue, reason: 'set-up: crash before delete');
      await openStore(f).list();
      expect(f.files.containsKey(backupFile), isFalse, reason: 'startup cleanup (step 6)');
      expect(anyV1Trace(f), isFalse);
    });

    test('R3 wipeAll deletes every file the store owns', () async {
      final (f, _) = await migratedAndFilled();
      f.files['$progressFile.tmp'] = utf8.encode('x');
      f.files['$backupFile.tmp'] = utf8.encode('x');
      await openStore(f).wipeAll();
      for (final name in storeOwnedFiles) {
        expect(f.files.containsKey(name), isFalse, reason: name);
      }
    });

    test('R4 removing another child leaves the backup', () async {
      final (f, _) = await migratedAndFilled();
      final store = openStore(f);
      final other = await store.add(
          NewChild(animal: Animal.fox, birthday: FullDate(2022, 8, 2), playLanguage: 'en'));
      expect(other.migratedFromV1, isFalse);
      await store.remove(other.id);
      expect(f.files[backupFile], v1Bytes);
    });
  });
}
