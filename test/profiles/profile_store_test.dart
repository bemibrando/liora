import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora_v6.dart';
import '../support/v6.dart';

/// The local profile store (ADR-003 rev 2 §1, §6; LIO-65 item 1): up to 10
/// children, each with their own progress, stickers and rest; remove wipes
/// the child and keeps only a tombstone; every child starts at L0.
void main() {
  NewChild child(int i, {AgeBand band = AgeBand.early, String lang = 'en'}) {
    final b = birthdayFor(band);
    return NewChild(
        animal: Animal.values[i % Animal.values.length],
        nickname: 'Kid $i',
        birthday: FullDate(b.year, b.month, b.day),
        playLanguage: lang);
  }

  Map<String, dynamic> fileProfiles(FakeStoreFiles f) =>
      f.json(progressFile)['profiles'] as Map<String, dynamic>;

  group('up to 10 children', () {
    test('the 11th add throws ProfileLimitReached and changes nothing', () async {
      final f = FakeStoreFiles();
      final store = openStore(f);
      for (var i = 0; i < ProfileStore.maxProfiles; i++) {
        await store.add(child(i));
      }
      expect(ProfileStore.maxProfiles, 10);
      expect(await store.list(), hasLength(10));
      final before = List.of(f.files[progressFile]!);
      await expectLater(store.add(child(10)), throwsA(isA<ProfileLimitReached>()));
      expect(f.files[progressFile], before);
      expect(await openStore(f).list(), hasLength(10));
    });

    test('a removed child (tombstone) does not count towards 10', () async {
      final store = openStore(FakeStoreFiles());
      final added = [for (var i = 0; i < 10; i++) await store.add(child(i))];
      await store.remove(added[3].id);
      expect(await store.list(), hasLength(9));
      await store.add(child(11));
      expect(await store.list(), hasLength(10));
    });

    test('list keeps the order children were added in, without removed ones', () async {
      final store = openStore(FakeStoreFiles());
      final a = await store.add(child(0));
      final b = await store.add(child(1));
      final c = await store.add(child(2));
      await store.remove(b.id);
      expect([for (final p in await store.list()) p.id], [a.id, c.id]);
    });

    test('ids are random 128-bit values and never repeat', () async {
      final store = openStore(FakeStoreFiles());
      final ids = {for (var i = 0; i < 10; i++) (await store.add(child(i))).id};
      expect(ids, hasLength(10));
      for (final id in ids) {
        expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(id), isTrue, reason: id);
      }
    });
  });

  group('what is saved for a child', () {
    test('animal, nickname, full birthday, play language and start lesson L0', () async {
      final f = FakeStoreFiles();
      final store = openStore(f);
      final p = await store.add(NewChild(
          animal: Animal.owl, nickname: 'Ken', birthday: FullDate(2022, 8, 2), playLanguage: 'ja'));
      expect(p.animal, Animal.owl);
      expect(p.nickname, 'Ken');
      expect((p.birthday as FullDate).year, 2022);
      expect((p.birthday as FullDate).month, 8);
      expect((p.birthday as FullDate).day, 2);
      expect(p.playLanguage, 'ja');
      expect(p.startLesson, 'L0');
      expect(p.needsDetails, isFalse);
      expect(p.migratedFromV1, isFalse);

      final saved = fileProfiles(f)[p.id] as Map<String, dynamic>;
      expect(saved['birthday'], {'y': 2022, 'm': 8, 'd': 2});
      expect(saved['startLesson'], 'L0');
      expect(saved['animal'], 'owl');
      expect(saved['playLanguage'], 'ja');
    });

    test('the nickname is optional', () async {
      final store = openStore(FakeStoreFiles());
      final p = await store.add(
          NewChild(animal: Animal.cat, birthday: FullDate(2020, 1, 21), playLanguage: 'en'));
      expect(p.nickname, isNull);
    });

    test('every child starts at Lesson 0 (board, 3 Dec), whatever the age', () async {
      final store = openStore(FakeStoreFiles());
      for (final band in AgeBand.values) {
        final p = await store.add(child(band.index, band: band));
        expect(p.startLesson, 'L0', reason: '$band');
      }
      // Ages outside 1½–8 are allowed and start at L0 too (LIO-68).
      final one = await store.add(NewChild(
          animal: Animal.frog, birthday: FullDate(2025, 9, 1), playLanguage: 'en'));
      final ten = await store.add(NewChild(
          animal: Animal.fox, birthday: FullDate(2016, 6, 1), playLanguage: 'en'));
      expect(one.startLesson, 'L0');
      expect(ten.startLesson, 'L0');
    });

    test('it survives a restart', () async {
      final f = FakeStoreFiles();
      final p = await openStore(f).add(child(4, lang: 'pt-BR'));
      final again = (await openStore(f).list()).single;
      expect(again.id, p.id);
      expect(again.nickname, 'Kid 4');
      expect(again.playLanguage, 'pt-BR');
    });

    test('update changes the details and keeps the progress', () async {
      final kids = kidsOf(2);
      final f = FakeStoreFiles({
        progressFile: encodeJson(v2Doc([
          Kid(kids[0].id, 'cat', earlyBirthday,
              nickname: 'A', events: [classCompleted('e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1', v6Now)]),
          kids[1],
        ])),
      });
      final store = openStore(f);
      final a = (await store.list()).first;
      await store.update(a.copyWith(nickname: 'Ana', playLanguage: 'ja'));
      final saved = fileProfiles(f)[a.id] as Map<String, dynamic>;
      expect(saved['nickname'], 'Ana');
      expect(saved['playLanguage'], 'ja');
      expect(saved['events'], hasLength(1));
      expect((saved['events'] as List).single['id'], 'e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1e1');
    });

    test('unknown fields in the file are kept through add, update and remove', () async {
      final doc = v2Doc(kidsOf(2))
        ..['futureTopLevel'] = {'x': 1}
        ..['settings']['futureSetting'] = true
        ..['profiles']['kid1']['futureChildField'] = 'keep';
      final f = FakeStoreFiles({progressFile: encodeJson(doc)});
      final store = openStore(f);
      final kid0 = (await store.list()).first;
      await store.add(child(5));
      await store.update(kid0.copyWith(nickname: 'Zé'));
      await store.remove(kid0.id);
      final saved = f.json(progressFile);
      expect(saved['futureTopLevel'], {'x': 1});
      expect(saved['settings']['futureSetting'], isTrue);
      expect(saved['profiles']['kid1']['futureChildField'], 'keep');
    });
  });

  group('the old single progress record becomes the first profile (nothing lost)', () {
    test('the migrated profile is hidden until the parent adds the first child; '
        'that add fills it and keeps every lesson and event', () async {
      final f = FakeStoreFiles({progressFile: encodeJson(v1Doc())});
      final store = openStore(f);
      expect(await store.list(), isEmpty);

      final first = await store.add(NewChild(
          animal: Animal.cat, nickname: 'Bia', birthday: FullDate(2024, 3, 14), playLanguage: 'pt-BR'));
      expect(first.migratedFromV1, isTrue);
      expect(first.needsDetails, isFalse);
      expect(first.startLesson, 'L0');

      final saved = fileProfiles(f)[first.id] as Map<String, dynamic>;
      final v1 = v1Doc()['profiles']['default'] as Map<String, dynamic>;
      expect(saved['lessons'], v1['lessons']);
      expect([for (final e in saved['events'] as List) (e as Map)['id']], containsAll(v1EventIds));
      expect(saved['events'], hasLength((v1['events'] as List).length));

      final second = await store.add(child(1));
      expect(second.migratedFromV1, isFalse, reason: 'add never sets migratedFromV1');
      expect(second.id, isNot(first.id));
      expect((fileProfiles(f)[second.id] as Map)['events'], isEmpty);
    });
  });

  group('remove', () {
    test('wipes that child\'s progress, stickers and rest, keeps only a tombstone, '
        'and leaves the other children alone', () async {
      final at = v6Now.subtract(const Duration(minutes: 10));
      final f = FakeStoreFiles({
        progressFile: encodeJson(v2Doc([
          Kid('aaaa', 'cat', earlyBirthday,
              nickname: 'Removed', events: [classCompleted('a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0', at)]),
          Kid('bbbb', 'bear', preschoolBirthday,
              nickname: 'Stays', events: [classCompleted('b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0', at)]),
        ])),
      });
      final store = openStore(f);
      await store.remove('aaaa');

      final saved = fileProfiles(f);
      final tomb = Map<String, dynamic>.from(saved['aaaa'] as Map);
      expect(tomb.keys.toSet(), {'id', 'deletedAt', 'rev'},
          reason: 'only a tombstone is left for sync: $tomb');
      final text = String.fromCharCodes(f.files[progressFile]!);
      expect(text.contains('Removed'), isFalse);
      expect(text.contains('a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0'), isFalse);

      expect([for (final p in await store.list()) p.id], ['bbbb']);
      expect((saved['bbbb'] as Map)['events'], hasLength(1));

      final play = StoreChildPlay(store, clock: FakeClock(v6Now));
      expect(await play.homeState('bbbb'), isA<Resting>(), reason: 'the other child keeps its rest');
      expect((await play.stickers('bbbb', 2026, 12)).days, contains(4));
    });
  });
}
