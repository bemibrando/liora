import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../progress/progress_doc.dart';
import '../progress/progress_service.dart';
import '../progress/progress_store.dart';
import 'age.dart';
import 'child_profile.dart';

/// The folder the store writes to. `writeAtomic` = temp file, flush, rename,
/// so a file is always either the whole old or the whole new version.
abstract interface class StoreFiles {
  Future<List<int>?> read(String name);
  Future<void> writeAtomic(String name, List<int> bytes);
  Future<void> delete(String name);
  Future<List<String>> list();
}

/// [StoreFiles] in the app's private folder (OS backup is off: allowBackup="false").
class IoStoreFiles implements StoreFiles {
  IoStoreFiles(this.dir);
  final Directory dir;

  File _file(String name) => File('${dir.path}/$name');

  @override
  Future<List<int>?> read(String name) async {
    final f = _file(name);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> writeAtomic(String name, List<int> bytes) async {
    await dir.create(recursive: true);
    final tmp = _file('$name.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(_file(name).path);
  }

  @override
  Future<void> delete(String name) async {
    final f = _file(name);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<List<String>> list() async {
    if (!await dir.exists()) return const [];
    return [
      for (final e in dir.listSync().whereType<File>()) e.uri.pathSegments.last,
    ];
  }
}

/// Up to 10 child profiles on this device (ADR-003 §1, §6).
abstract interface class ProfileStore {
  static const maxProfiles = 10;

  /// Live children in the order they were added, without the migrated
  /// profile that still waits for its details.
  Future<List<ChildProfile>> list();

  /// Fills the migrated v1 profile first; otherwise adds a new child.
  /// Throws [ProfileLimitReached] when 10 children exist.
  Future<ChildProfile> add(NewChild c);

  Future<void> update(ChildProfile p);

  /// Wipes the child and keeps only a tombstone for sync. Removing the
  /// migrated child also deletes the v1 backup.
  Future<void> remove(String id);

  /// Deletes every file the store owns.
  Future<void> wipeAll();

  /// The lessons and events of one child, in the shape the class engine reads.
  ProgressStore progressFor(String childId);

  Future<AppSettings> settings();
  Future<void> saveSettings(AppSettings s);
}

const _progressFile = 'progress.json';
const _backupFile = 'progress.v1.bak.json';
const _ownedFiles = [
  _progressFile,
  '$_progressFile.tmp',
  _backupFile,
  '$_backupFile.tmp',
];

/// 128 random bits as lowercase hex.
String _hexId(Random r) =>
    [for (var i = 0; i < 16; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();

Map<String, dynamic> _copy(Map<String, dynamic> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

Map<String, dynamic> _mapOr(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

/// Moves a schema v1 file (one `profiles.default`) into schema v2 (ADR-003 §1,
/// step 4). Pure. A v2 or higher document is returned unchanged.
/// The v1 profile becomes one profile with `needsDetails` and
/// `migratedFromV1`; its lessons, events (ids kept) and unknown fields move
/// unchanged. An event without an id gets one from [newId].
Map<String, dynamic> migrateV1toV2(Map<String, dynamic> json,
    {required String Function() newId, required DateTime now}) {
  final version = (json['schemaVersion'] as num?)?.toInt() ?? 1;
  if (version >= 2) return json;

  final v1 = _copy(json);
  final settings = _mapOr(v1['settings']);
  final language = settings['language'] as String?;
  final oldProfile = _mapOr(_mapOr(v1['profiles'])['default']);
  final id = newId();
  final at = now.toUtc().toIso8601String();

  final events = [
    for (final e in (oldProfile['events'] as List?) ?? const [])
      if (e is Map)
        () {
          final m = e.cast<String, dynamic>();
          return m['id'] == null ? {...m, 'id': newId()} : m;
        }(),
  ];

  final profile = <String, dynamic>{
    ...oldProfile,
    'id': id,
    'createdAt': at,
    'updatedAt': at,
    'rev': 1,
    'needsDetails': true,
    'migratedFromV1': true,
    if (language != null && language.isNotEmpty) 'playLanguage': language,
    'startLesson': 'L0',
    'lessons': _mapOr(oldProfile['lessons']),
    'events': events,
  };

  return {
    ...v1,
    'schemaVersion': 2,
    'deviceId': v1['deviceId'] ?? newId(),
    'settings': {
      ...settings,
      if (language != null && language.isNotEmpty) 'parentLanguage': language,
      'setup': {'accountDone': false, 'voicePacks': <String, dynamic>{}, ..._mapOr(settings['setup'])},
    },
    'profileOrder': [id],
    'profiles': {id: profile},
  };
}

/// The profile store in one JSON file, `progress.json` (ADR-003 §1).
///
/// Loading (once, on first use): delete leftover temp files; a v2 or newer
/// file is used as it is and never written by a load; a v1 file is copied to
/// `progress.v1.bak.json`, migrated in memory and committed with one atomic
/// write; then the backup is deleted if no live child came from it. A crash
/// at any step leaves either the whole v1 or the whole v2 file, and running
/// again never makes a second migrated profile.
class JsonFileProfileStore implements ProfileStore {
  JsonFileProfileStore(this._files, {required Clock clock, required Random random})
      : _clock = clock,
        _random = random;

  final StoreFiles _files;
  final Clock _clock;
  final Random _random;

  Map<String, dynamic>? _doc;
  bool _readOnly = false;
  Future<void> _queue = Future.value();

  /// Runs store operations one at a time, in call order.
  Future<T> _serial<T>(Future<T> Function() op) {
    final result = _queue.then((_) => op());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Map<String, dynamic>> _load() async {
    final loaded = _doc;
    if (loaded != null) return loaded;

    // 1. A save that never reached its rename leaves a temp file: drop it.
    final names = await _files.list();
    for (final tmp in ['$_progressFile.tmp', '$_backupFile.tmp']) {
      if (names.contains(tmp)) await _files.delete(tmp);
    }

    // 2. Read. No file yet: a new install, nothing written until a change.
    final bytes = await _files.read(_progressFile);
    Map<String, dynamic> doc;
    if (bytes == null) {
      doc = _emptyDoc();
    } else {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic>) throw const FormatException('progress.json is not an object');
      final version = (json['schemaVersion'] as num?)?.toInt() ?? 1;
      if (version > 2) {
        // A newer app wrote this file: read what we can, never write it.
        _readOnly = true;
        doc = json;
      } else if (version == 2) {
        doc = json;
      } else {
        // 3. Keep the v1 bytes before anything changes.
        final backup = await _files.read(_backupFile);
        if (backup == null || !listEquals(backup, bytes)) {
          await _files.writeAtomic(_backupFile, bytes);
        }
        // 4–5. Migrate in memory, then one atomic write replaces v1.
        doc = migrateV1toV2(json, newId: () => _newId(json), now: _clock.now());
        await _files.writeAtomic(_progressFile, _encode(doc));
      }
    }

    // 6. The backup lives only as long as the migrated child.
    if (_readOnly) {
      _doc = doc;
      return doc;
    }
    final anyMigrated = _profiles(doc).values.any((p) => _isLive(p) && p['migratedFromV1'] == true);
    if (!anyMigrated && (await _files.list()).contains(_backupFile)) {
      await _files.delete(_backupFile);
    }
    _doc = doc;
    return doc;
  }

  Map<String, dynamic> _emptyDoc() => {
        'schemaVersion': 2,
        'deviceId': _hexId(_random),
        'settings': <String, dynamic>{
          'sfxVolume': AppSettings.defaultSfxVolume,
          'musicVolume': AppSettings.defaultMusicVolume,
          'setup': {'accountDone': false, 'voicePacks': <String, dynamic>{}},
        },
        'profileOrder': <dynamic>[],
        'profiles': <String, dynamic>{},
      };

  /// A random id not used by any profile or event in [doc].
  String _newId(Map<String, dynamic> doc) {
    final text = jsonEncode(doc);
    while (true) {
      final id = _hexId(_random);
      if (!text.contains(id)) return id;
    }
  }

  static List<int> _encode(Map<String, dynamic> doc) => utf8.encode(jsonEncode(doc));

  Future<void> _commit(Map<String, dynamic> next) async {
    if (_readOnly) throw UnsupportedError('progress.json was written by a newer Liora');
    await _files.writeAtomic(_progressFile, _encode(next));
    _doc = next;
  }

  static Map<String, dynamic> _profiles(Map<String, dynamic> doc) => _mapOr(doc['profiles']);

  static bool _isLive(Object? p) => p is Map && p['deletedAt'] == null;

  static ChildProfile? _toProfile(String id, Object? raw) {
    if (raw is! Map || raw['deletedAt'] != null) return null;
    final p = raw.cast<String, dynamic>();
    final b = _mapOr(p['birthday']);
    final animal = Animal.values.asNameMap()[p['animal']];
    if (animal == null || b['y'] == null || b['m'] == null) return null;
    return ChildProfile(
      id: id,
      animal: animal,
      nickname: p['nickname'] as String?,
      birthday: FullDate((b['y'] as num).toInt(), (b['m'] as num).toInt(), ((b['d'] as num?) ?? 1).toInt()),
      playLanguage: p['playLanguage'] as String? ?? 'en',
      startLesson: p['startLesson'] as String? ?? 'L0',
      needsDetails: p['needsDetails'] == true,
      migratedFromV1: p['migratedFromV1'] == true,
      ageNoteSeen: p['ageNoteSeen'] == true,
    );
  }

  List<String> _order(Map<String, dynamic> doc) {
    final profiles = _profiles(doc);
    final order = [for (final id in (doc['profileOrder'] as List?) ?? const []) '$id'];
    for (final id in profiles.keys) {
      if (!order.contains(id)) order.add(id);
    }
    return order;
  }

  List<ChildProfile> _live(Map<String, dynamic> doc) {
    final profiles = _profiles(doc);
    return [
      for (final id in _order(doc))
        if (_toProfile(id, profiles[id]) case final p? when !p.needsDetails) p,
    ];
  }

  String? _waitingMigrated(Map<String, dynamic> doc) {
    for (final e in _profiles(doc).entries) {
      final p = e.value;
      if (p is Map && p['deletedAt'] == null && p['needsDetails'] == true && p['migratedFromV1'] == true) {
        return e.key;
      }
    }
    return null;
  }

  static Map<String, dynamic> _birthdayJson(Birthday b) => switch (b) {
        FullDate(:final year, :final month, :final day) => {'y': year, 'm': month, 'd': day},
      };

  @override
  Future<List<ChildProfile>> list() => _serial(() async => _live(await _load()));

  /// The migrated v1 profile while it waits for details (Add child fills it
  /// in and reads its stored `ageNoteSeen`), or null.
  Future<ChildProfile?> waitingForDetails() => _serial(() async {
        final doc = await _load();
        final id = _waitingMigrated(doc);
        if (id == null) return null;
        final p = _profiles(doc)[id] as Map;
        final b = _mapOr(p['birthday']);
        return ChildProfile(
          id: id,
          animal: Animal.values.asNameMap()[p['animal']] ?? Animal.cat,
          nickname: p['nickname'] as String?,
          birthday: b['y'] == null
              ? FullDate(_clock.now().year, 1, 1)
              : FullDate((b['y'] as num).toInt(), (b['m'] as num).toInt(), ((b['d'] as num?) ?? 1).toInt()),
          playLanguage: p['playLanguage'] as String? ?? 'en',
          needsDetails: true,
          migratedFromV1: true,
          ageNoteSeen: p['ageNoteSeen'] == true,
        );
      });

  @override
  Future<ChildProfile> add(NewChild c) => _serial(() async {
        final doc = _copy(await _load());
        final profiles = _profiles(doc);
        final now = _clock.now().toUtc().toIso8601String();
        final details = <String, dynamic>{
          'animal': c.animal.name,
          'birthday': _birthdayJson(c.birthday),
          'playLanguage': c.playLanguage,
          'startLesson': 'L0',
          'updatedAt': now,
        };
        String id;
        final waiting = _waitingMigrated(doc);
        if (waiting != null) {
          id = waiting;
          final p = _mapOr(profiles[id])
            ..addAll(details)
            ..remove('needsDetails')
            ..['rev'] = ((profiles[id]['rev'] as num?) ?? 0).toInt() + 1;
          _setNickname(p, c.nickname);
          if (c.ageNoteSeen || p['ageNoteSeen'] == true) p['ageNoteSeen'] = true;
          profiles[id] = p;
        } else {
          if (_live(doc).length >= ProfileStore.maxProfiles) throw ProfileLimitReached();
          id = _newId(doc);
          final p = <String, dynamic>{
            'id': id,
            'createdAt': now,
            'rev': 1,
            ...details,
            'lessons': <String, dynamic>{},
            'events': <dynamic>[],
            if (c.ageNoteSeen) 'ageNoteSeen': true,
          };
          _setNickname(p, c.nickname);
          profiles[id] = p;
          doc['profileOrder'] = [..._order(doc).where((x) => x != id), id];
        }
        doc['profiles'] = profiles;
        await _commit(doc);
        return _toProfile(id, profiles[id])!;
      });

  static void _setNickname(Map<String, dynamic> p, String? nickname) {
    final n = nickname?.trim();
    if (n == null || n.isEmpty) {
      p.remove('nickname');
    } else {
      p['nickname'] = n;
    }
  }

  @override
  Future<void> update(ChildProfile c) => _serial(() async {
        final doc = _copy(await _load());
        final profiles = _profiles(doc);
        final old = profiles[c.id];
        if (old is! Map || old['deletedAt'] != null) throw StateError('no child ${c.id}');
        final p = old.cast<String, dynamic>()
          ..['animal'] = c.animal.name
          ..['birthday'] = _birthdayJson(c.birthday)
          ..['playLanguage'] = c.playLanguage
          ..['updatedAt'] = _clock.now().toUtc().toIso8601String()
          ..['rev'] = ((old['rev'] as num?) ?? 0).toInt() + 1;
        _setNickname(p, c.nickname);
        // Once true, never set back to false (v8-design §1, N12).
        if (c.ageNoteSeen || old['ageNoteSeen'] == true) p['ageNoteSeen'] = true;
        profiles[c.id] = p;
        doc['profiles'] = profiles;
        await _commit(doc);
      });

  @override
  Future<void> remove(String id) => _serial(() async {
        final doc = _copy(await _load());
        final profiles = _profiles(doc);
        final old = profiles[id];
        if (old is! Map || old['deletedAt'] != null) return;
        final wasMigrated = old['migratedFromV1'] == true;
        profiles[id] = {
          'id': id,
          'deletedAt': _clock.now().toUtc().toIso8601String(),
          'rev': ((old['rev'] as num?) ?? 0).toInt() + 1,
        };
        doc['profiles'] = profiles;
        doc['profileOrder'] = [for (final x in _order(doc)) if (x != id) x];
        await _commit(doc);
        // The v1 backup is that child's data too (LIO-74). A crash before this
        // delete is cleaned up on the next load.
        if (wasMigrated) await _files.delete(_backupFile);
      });

  @override
  Future<void> wipeAll() => _serial(() async {
        for (final name in _ownedFiles) {
          await _files.delete(name);
        }
        _doc = null;
        _readOnly = false;
      });

  @override
  Future<AppSettings> settings() => _serial(() async {
        final s = _mapOr((await _load())['settings']);
        final setup = _mapOr(s['setup']);
        return AppSettings(
          parentLanguage: s['parentLanguage'] as String?,
          sfxVolume: (s['sfxVolume'] as num?)?.toDouble() ?? AppSettings.defaultSfxVolume,
          musicVolume: (s['musicVolume'] as num?)?.toDouble() ?? AppSettings.defaultMusicVolume,
          accountDone: setup['accountDone'] == true,
          accountVia: setup['accountVia'] as String?,
          voicePacks: {
            for (final e in _mapOr(setup['voicePacks']).entries) e.key: e.value == true,
          },
        );
      });

  @override
  Future<void> saveSettings(AppSettings a) => _serial(() async {
        final doc = _copy(await _load());
        final s = _mapOr(doc['settings']);
        final setup = _mapOr(s['setup']);
        if (a.parentLanguage != null) s['parentLanguage'] = a.parentLanguage;
        s['sfxVolume'] = a.sfxVolume;
        s['musicVolume'] = a.musicVolume;
        setup['accountDone'] = a.accountDone;
        if (a.accountVia != null) setup['accountVia'] = a.accountVia;
        setup['voicePacks'] = {..._mapOr(setup['voicePacks']), ...a.voicePacks};
        s['setup'] = setup;
        doc['settings'] = s;
        await _commit(doc);
      });

  @override
  ProgressStore progressFor(String childId) => _ChildProgressStore(this, childId);

  /// The child's lessons and events as a schema v1 [ProgressDoc].
  Future<ProgressDoc> _progressDoc(String childId) => _serial(() async {
        final doc = await _load();
        final p = _mapOr(_profiles(doc)[childId]);
        return ProgressDoc.fromJson({
          'schemaVersion': 1,
          'deviceId': doc['deviceId'],
          'settings': {'language': p['playLanguage']},
          'profiles': {
            ProgressDoc.profileId: {
              'lessons': _mapOr(p['lessons']),
              'events': (p['events'] as List?) ?? const [],
            },
          },
        });
      });

  /// Saves lessons and events back into the child's profile in one write.
  Future<void> _saveProgress(String childId, ProgressDoc progress) => _serial(() async {
        final doc = _copy(await _load());
        final profiles = _profiles(doc);
        final p = profiles[childId];
        if (p is! Map || p['deletedAt'] != null) return; // removed meanwhile: nothing to keep
        final from = _mapOr(_mapOr(progress.toJson()['profiles'])[ProgressDoc.profileId]);
        profiles[childId] = {...p.cast<String, dynamic>(), 'lessons': from['lessons'], 'events': from['events']};
        doc['profiles'] = profiles;
        await _commit(doc);
      });
}

class _ChildProgressStore implements ProgressStore {
  _ChildProgressStore(this._store, this._childId);
  final JsonFileProfileStore _store;
  final String _childId;

  @override
  Future<ProgressDoc> load() => _store._progressDoc(_childId);

  @override
  Future<void> save(ProgressDoc doc) => _store._saveProgress(_childId, doc);
}

/// The store in memory only (tests, previews).
class InMemoryProfileStore extends JsonFileProfileStore {
  InMemoryProfileStore([Map<String, dynamic>? json])
      : super(_MemoryFiles(json), clock: const SystemClock(), random: Random.secure());
}

class _MemoryFiles implements StoreFiles {
  _MemoryFiles(Map<String, dynamic>? json) {
    if (json != null) _files[_progressFile] = utf8.encode(jsonEncode(json));
  }
  final _files = <String, List<int>>{};

  @override
  Future<List<int>?> read(String name) async => _files[name];
  @override
  Future<void> writeAtomic(String name, List<int> bytes) async => _files[name] = List.of(bytes);
  @override
  Future<void> delete(String name) async => _files.remove(name);
  @override
  Future<List<String>> list() async => _files.keys.toList();
}
