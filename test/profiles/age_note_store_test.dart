import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';
import '../support/v8.dart';

/// v8 per-child flag `ageNoteSeen` in the profile store (`v8-design` §1 on
/// LIO-85): default false, a missing field reads as false, the migrated v1
/// profile starts false, schema stays v2, and once true it is never set back
/// to false by a save. Each child has its own flag; Remove wipes it.
void main() {
  Map<String, dynamic> saved(FakeStoreFiles f, String id) =>
      (f.json(progressFile)['profiles'] as Map<String, dynamic>)[id] as Map<String, dynamic>;

  final under = FullDate(2025, 6, 9); // 17 months on 4 Dec 2026
  final older = FullDate(2024, 3, 14); // 2 y 8 m

  group('N12: loading and saving the flag', () {
    test('a profile without the field loads as false', () async {
      final f = FakeStoreFiles({progressFile: encodeJson(v2Doc(kidsOf(2)))});
      expect(saved(f, 'kid0').containsKey('ageNoteSeen'), isFalse, reason: 'set-up');
      for (final p in await openStore(f).list()) {
        expect(p.ageNoteSeen, isFalse, reason: p.id);
      }
    });

    test('loading a v2 file never writes it (no migration for the new field)', () async {
      final f = FakeStoreFiles({progressFile: encodeJson(v2Doc(kidsOf(2)))});
      final before = List.of(f.files[progressFile]!);
      await openStore(f).list();
      expect(f.files[progressFile], before);
      expect(f.json(progressFile)['schemaVersion'], 2, reason: 'schema stays v2');
    });

    test('true and false round-trip through the file and a restart', () async {
      final f = FakeStoreFiles({
        progressFile: encodeJson(withAgeNoteSeen(v2Doc([
          Kid('seen', 'cat', toddlerBirthday, nickname: 'Seen'),
          Kid('not', 'fox', toddlerBirthday, nickname: 'Not'),
        ]), {'seen': true, 'not': false})),
      });
      final byId = {for (final p in await openStore(f).list()) p.id: p};
      expect(byId['seen']!.ageNoteSeen, isTrue);
      expect(byId['not']!.ageNoteSeen, isFalse);

      // A save of another field keeps both values in the file.
      final store = openStore(f);
      await store.update(byId['not']!.copyWith(nickname: 'Still not'));
      await store.update(byId['seen']!.copyWith(nickname: 'Still seen'));
      expect(saved(f, 'seen')['ageNoteSeen'], isTrue);
      expect(saved(f, 'not')['ageNoteSeen'] ?? false, isFalse);
      final again = {for (final p in await openStore(f).list()) p.id: p.ageNoteSeen};
      expect(again, {'seen': true, 'not': false});
    });

    test('add: a new child is false by default and stores the value it is given', () async {
      final f = FakeStoreFiles();
      final store = openStore(f);
      final plain = await store.add(NewChild(animal: Animal.cat, birthday: older, playLanguage: 'en'));
      expect(plain.ageNoteSeen, isFalse);
      expect(saved(f, plain.id)['ageNoteSeen'] ?? false, isFalse, reason: 'false or left out');

      final seen = await store.add(
          NewChild(animal: Animal.owl, birthday: under, playLanguage: 'en', ageNoteSeen: true));
      expect(seen.ageNoteSeen, isTrue);
      expect(saved(f, seen.id)['ageNoteSeen'], isTrue);
      expect((await openStore(f).list()).firstWhere((p) => p.id == seen.id).ageNoteSeen, isTrue);
    });

    test('the flag is written in the same single write as the rest of the profile', () async {
      final f = FakeStoreFiles();
      final store = openStore(f);
      await store.list();
      final writes = f.writesTo(progressFile);
      final p = await store.add(
          NewChild(animal: Animal.owl, birthday: under, playLanguage: 'en', ageNoteSeen: true));
      expect(f.writesTo(progressFile), writes + 1, reason: 'one atomic write for add');
      final w2 = f.writesTo(progressFile);
      await store.update(p.copyWith(nickname: 'Lia', birthday: older));
      expect(f.writesTo(progressFile), w2 + 1, reason: 'one atomic write for update');
    });

    test('a migrated v1 profile starts false, also after Add child fills it', () async {
      final f = FakeStoreFiles({progressFile: encodeJson(v1Doc())});
      final store = openStore(f);
      expect(await store.list(), isEmpty, reason: 'waiting for details');
      final migratedId = (f.json(progressFile)['profiles'] as Map).keys.single as String;
      expect(saved(f, migratedId)['ageNoteSeen'] ?? false, isFalse);

      final first = await store.add(NewChild(animal: Animal.cat, birthday: older, playLanguage: 'pt-BR'));
      expect(first.migratedFromV1, isTrue);
      expect(first.ageNoteSeen, isFalse);
      expect(saved(f, first.id)['ageNoteSeen'] ?? false, isFalse);
    });

    test('Add child filling the migrated profile with ageNoteSeen true stores true', () async {
      final f = FakeStoreFiles({progressFile: encodeJson(v1Doc())});
      final store = openStore(f);
      final first = await store.add(
          NewChild(animal: Animal.cat, birthday: under, playLanguage: 'en', ageNoteSeen: true));
      expect(first.migratedFromV1, isTrue);
      expect(saved(f, first.id)['ageNoteSeen'], isTrue);
    });

    test('true is never reset by a save: a birthday of 1½ or more, or an explicit false',
        () async {
      final f = FakeStoreFiles({
        progressFile: encodeJson(withAgeNoteSeen(v2Doc([
          Kid('lia', 'rabbit', DateTime(2025, 6, 9), nickname: 'Lia'),
        ]), {'lia': true})),
      });
      final store = openStore(f);
      final lia = (await store.list()).single;

      await store.update(lia.copyWith(birthday: older));
      expect(saved(f, 'lia')['ageNoteSeen'], isTrue, reason: 'birthday changed to 1½ or more');

      await store.update((await store.list()).single.copyWith(ageNoteSeen: false));
      expect(saved(f, 'lia')['ageNoteSeen'], isTrue, reason: 'an explicit false is ignored');
      expect((await openStore(f).list()).single.ageNoteSeen, isTrue);
    });

    test('unknown fields next to the flag are still kept', () async {
      final doc = withAgeNoteSeen(v2Doc([Kid('a', 'cat', toddlerBirthday)]), {'a': true})
        ..['profiles']['a']['futureChildField'] = 'keep';
      final f = FakeStoreFiles({progressFile: encodeJson(doc)});
      final store = openStore(f);
      await store.update((await store.list()).single.copyWith(nickname: 'A'));
      expect(saved(f, 'a')['futureChildField'], 'keep');
      expect(saved(f, 'a')['ageNoteSeen'], isTrue);
    });
  });

  group('N6: each child has its own flag', () {
    test('setting one child\'s flag leaves the others false', () async {
      final f = FakeStoreFiles({
        progressFile: encodeJson(v2Doc([
          Kid('a', 'cat', DateTime(2025, 6, 9), nickname: 'A'),
          Kid('b', 'fox', DateTime(2025, 7, 1), nickname: 'B'),
        ])),
      });
      final store = openStore(f);
      final a = (await store.list()).firstWhere((p) => p.id == 'a');
      await store.update(a.copyWith(ageNoteSeen: true));
      final byId = {for (final p in await openStore(f).list()) p.id: p.ageNoteSeen};
      expect(byId, {'a': true, 'b': false});
    });

    test('Remove wipes the flag with the child (only the tombstone is left)', () async {
      final f = FakeStoreFiles({
        progressFile: encodeJson(withAgeNoteSeen(v2Doc([
          Kid('gone', 'cat', DateTime(2025, 6, 9)),
          Kid('stay', 'fox', DateTime(2025, 6, 9)),
        ]), {'gone': true, 'stay': true})),
      });
      final store = openStore(f);
      await store.remove('gone');
      expect(saved(f, 'gone').keys.toSet(), {'id', 'deletedAt', 'rev'});
      expect(saved(f, 'stay')['ageNoteSeen'], isTrue);
    });
  });
}
