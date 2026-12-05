/// Plays one recorded clip (contract v6). Clip ids are the LIO-62 voice keys
/// and `sfx.sleepy`; files are `assets/audio/<lang>/<clipId>.m4a`.
abstract interface class ClipOut {
  /// Completes when the clip ends (or is stopped).
  Future<void> play(String clipId, {required String lang});
  Future<void> stop();
}
