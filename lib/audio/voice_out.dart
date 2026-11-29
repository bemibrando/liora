import '../phrases/phrase_request.dart';

/// Plays spoken lines. Only one line plays at a time.
abstract interface class VoiceOut {
  /// Completes when the line has finished playing (or was stopped).
  Future<void> say(PhraseRequest line);

  /// Stops the line that is playing, if any.
  Future<void> stop();
}
