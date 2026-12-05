import 'dart:convert';
import 'dart:math';

import '../engine/setup_resolver.dart';

/// The whole saved progress, schema v1 (ADR-001 §7). Holds no personal data:
/// `deviceId` is random and never leaves the device.
class ProgressDoc {
  ProgressDoc._(this._json);

  ProgressDoc.empty()
      : _json = {
          'schemaVersion': schemaVersion,
          'deviceId': randomHex(),
          'settings': <String, dynamic>{},
          'profiles': {'default': _emptyProfile()},
        };

  /// Unknown fields are kept as they are, so newer files are not damaged.
  factory ProgressDoc.fromJson(Map<String, dynamic> json) {
    final copy = _deepCopy(json);
    copy['schemaVersion'] ??= schemaVersion;
    copy['deviceId'] ??= randomHex();
    copy['settings'] = _mapOr(copy['settings']);
    final profiles = copy['profiles'] = _mapOr(copy['profiles']);
    final profile = profiles[profileId] = _mapOr(profiles[profileId]);
    profile['lessons'] = _mapOr(profile['lessons']);
    profile['events'] = profile['events'] is List ? profile['events'] : <dynamic>[];
    return ProgressDoc._(copy);
  }

  static const schemaVersion = 1;

  /// One progress record for now; child profiles come later.
  static const profileId = 'default';

  final Map<String, dynamic> _json;

  Map<String, dynamic> toJson() => _deepCopy(_json);

  Map<String, dynamic> get _profile =>
      (_json['profiles'] as Map<String, dynamic>)[profileId] as Map<String, dynamic>;
  Map<String, dynamic> get _lessons => _profile['lessons'] as Map<String, dynamic>;
  Map<String, dynamic> get _settings => _json['settings'] as Map<String, dynamic>;

  String? get language => _settings['language'] as String?;
  set language(String? lang) => _settings['language'] = lang;

  int sessionsCompleted(String lessonId) =>
      ((_lessons[lessonId] as Map?)?['sessionsCompleted'] as num?)?.toInt() ?? 0;

  LessonSetup? lessonSetup(String lessonId) {
    final l = _lessons[lessonId];
    if (l is! Map || l['setup'] is! Map || l['setupSeed'] is! num) return null;
    return LessonSetup(
        slots: (l['setup'] as Map).cast<String, String>(),
        setupSeed: (l['setupSeed'] as num).toInt());
  }

  void saveSetup(String lessonId, LessonSetup setup) {
    final l = _lessons.putIfAbsent(lessonId, () => <String, dynamic>{}) as Map<String, dynamic>;
    l['setup'] = Map<String, dynamic>.of(setup.slots);
    l['setupSeed'] = setup.setupSeed;
    l['sessionsCompleted'] ??= 0;
  }

  /// Counts a completed session and records an append-only event. A class
  /// (L0) also records its sticker day (`YYYY-MM-DD`) and per-step counts
  /// (`{"1": {"idleHelpCount": n, "backTapCount": n}, …}`). It also starts
  /// the rest before the next class.
  void addCompletedSession(String lessonId, DateTime at,
      {String? sticker, Map<String, Map<String, int>>? steps}) {
    final l = _lessons.putIfAbsent(lessonId, () => <String, dynamic>{}) as Map<String, dynamic>;
    l['sessionsCompleted'] = sessionsCompleted(lessonId) + 1;
    (_profile['events'] as List).add({
      'id': randomHex(),
      'type': 'sessionCompleted',
      'lessonId': lessonId,
      'at': at.toUtc().toIso8601String(),
      'sticker': ?sticker,
      'steps': ?steps,
    });
    restFrom = at;
  }

  /// When the rest before the next class began: the last completed class,
  /// or an earlier time if the device clock was set back since.
  DateTime? get restFrom {
    final v = _profile['restFrom'];
    return v is String ? DateTime.tryParse(v) : null;
  }

  set restFrom(DateTime? at) => _profile['restFrom'] = at?.toUtc().toIso8601String();

  /// Every sticker day saved by a completed class, oldest first.
  List<String> get stickerDays => [
        for (final e in _profile['events'] as List)
          if (e is Map && e['sticker'] is String) e['sticker'] as String
      ];

  /// Back to the start: no lessons, no events. Settings are kept.
  void resetProfile() =>
      (_json['profiles'] as Map<String, dynamic>)[profileId] = _emptyProfile();

  static Map<String, dynamic> _emptyProfile() =>
      {'lessons': <String, dynamic>{}, 'events': <dynamic>[]};

  static Map<String, dynamic> _mapOr(Object? v) =>
      v is Map<String, dynamic> ? v : <String, dynamic>{};

  static Map<String, dynamic> _deepCopy(Map<String, dynamic> m) =>
      jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

  static final _secure = Random.secure();

  /// 128 random bits as hex.
  static String randomHex() =>
      [for (var i = 0; i < 16; i++) _secure.nextInt(256).toRadixString(16).padLeft(2, '0')]
          .join();
}
