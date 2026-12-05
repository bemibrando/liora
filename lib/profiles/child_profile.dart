import 'age.dart';

/// The six animal characters (preview v6).
enum Animal { cat, bear, rabbit, frog, fox, owl }

/// One child on this device (ADR-003 §1). Each child has its own progress,
/// stickers and rest; those live in the store, not here.
class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.animal,
    this.nickname,
    required this.birthday,
    required this.playLanguage,
    this.startLesson = 'L0',
    this.needsDetails = false,
    this.migratedFromV1 = false,
    this.ageNoteSeen = false,
  });

  final String id;
  final Animal animal;

  /// Only grown-ups see it; it never appears on child screens.
  final String? nickname;
  final Birthday birthday;
  final String playLanguage;
  final String startLesson;

  /// The migrated v1 profile, waiting for Add child to fill it in.
  final bool needsDetails;
  final bool migratedFromV1;

  /// The v8 under-1½ note has been shown and confirmed for this child.
  final bool ageNoteSeen;

  ChildProfile copyWith({
    Animal? animal,
    String? nickname,
    Birthday? birthday,
    String? playLanguage,
    bool? ageNoteSeen,
  }) =>
      ChildProfile(
        id: id,
        animal: animal ?? this.animal,
        nickname: nickname ?? this.nickname,
        birthday: birthday ?? this.birthday,
        playLanguage: playLanguage ?? this.playLanguage,
        startLesson: startLesson,
        needsDetails: needsDetails,
        migratedFromV1: migratedFromV1,
        ageNoteSeen: ageNoteSeen ?? this.ageNoteSeen,
      );

  /// The same profile with no nickname (Edit with an empty nickname field).
  ChildProfile withoutNickname() => ChildProfile(
        id: id,
        animal: animal,
        birthday: birthday,
        playLanguage: playLanguage,
        startLesson: startLesson,
        needsDetails: needsDetails,
        migratedFromV1: migratedFromV1,
        ageNoteSeen: ageNoteSeen,
      );
}

/// What Add child saves.
class NewChild {
  NewChild({
    required this.animal,
    this.nickname,
    required this.birthday,
    required this.playLanguage,
    this.ageNoteSeen = false,
  });

  final Animal animal;
  final String? nickname;
  final Birthday birthday;
  final String playLanguage;
  final bool ageNoteSeen;
}

/// Thrown by `ProfileStore.add` when 10 children already exist.
class ProfileLimitReached implements Exception {
  @override
  String toString() => 'ProfileLimitReached: at most 10 children';
}

/// Device-wide settings (ADR-003 §1, `settings` in the file).
class AppSettings {
  const AppSettings({
    this.parentLanguage,
    this.sfxVolume = defaultSfxVolume,
    this.musicVolume = defaultMusicVolume,
    this.accountDone = false,
    this.accountVia,
    this.voicePacks = const {},
  });

  /// The values the settings screen shows before a parent moves a slider.
  static const defaultSfxVolume = 0.7;
  static const defaultMusicVolume = 0.4;

  final String? parentLanguage;
  final double sfxVolume;
  final double musicVolume;
  final bool accountDone;
  final String? accountVia;
  final Map<String, bool> voicePacks;

  AppSettings copyWith({
    String? parentLanguage,
    double? sfxVolume,
    double? musicVolume,
    bool? accountDone,
    String? accountVia,
    Map<String, bool>? voicePacks,
  }) =>
      AppSettings(
        parentLanguage: parentLanguage ?? this.parentLanguage,
        sfxVolume: sfxVolume ?? this.sfxVolume,
        musicVolume: musicVolume ?? this.musicVolume,
        accountDone: accountDone ?? this.accountDone,
        accountVia: accountVia ?? this.accountVia,
        voicePacks: voicePacks ?? this.voicePacks,
      );
}
