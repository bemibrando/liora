import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Plays clips by key (`col.red`, `music.open`, …). Used by the class screens
/// (L0 and the v6 screens).
abstract interface class ClipOut {
  /// Completes when the clip ends (or is stopped).
  Future<void> play(String clipId, {required String lang});

  /// Stops every clip that is playing.
  Future<void> stop();
}

/// Music and sound effects have no words and are shared by all languages.
bool isMusicClipId(String id) => id.startsWith('music.') || id.startsWith('sfx.');

/// Bundled asset path of a clip: `assets/audio/<lang>/<key>.m4a`, or
/// `assets/audio/sfx/<key>.m4a` for music and sound.
String clipAsset(String clipId, String lang) =>
    isMusicClipId(clipId) ? 'assets/audio/sfx/$clipId.m4a' : 'assets/audio/$lang/$clipId.m4a';

/// Plays bundled clips with two players: one for voice, one for music. A new
/// voice clip first stops the one playing, so two voice lines never overlap;
/// music may play under a voice line. Every clip started is logged by key
/// in [log] (debug builds only), for tests on a device.
class JustAudioClipOut implements ClipOut {
  final _voice = _Channel();
  final _music = _Channel();

  /// The keys of the clips started, in order (debug builds only).
  final log = <String>[];

  @override
  Future<void> play(String clipId, {required String lang}) {
    if (kDebugMode) {
      log.add(clipId);
      debugPrint('clip: $clipId ($lang)');
    }
    return (isMusicClipId(clipId) ? _music : _voice).play(clipAsset(clipId, lang));
  }

  @override
  Future<void> stop() => Future.wait([_voice.stop(), _music.stop()]);

  Future<void> dispose() => Future.wait([_voice.dispose(), _music.dispose()]);
}

class _Channel {
  final AudioPlayer _player = AudioPlayer();
  Completer<void>? _playing;
  int _generation = 0;

  Future<void> play(String asset) async {
    await stop();
    final generation = ++_generation;
    final done = _playing = Completer<void>();
    try {
      final length = await _player.setAsset(asset);
      if (generation != _generation) return;
      final finished = _player.processingStateStream.firstWhere((s) => s == ProcessingState.completed);
      unawaited(_player.play());
      await Future.any([
        finished,
        done.future,
        // Safety net: never wait forever for a completion event.
        Future<void>.delayed((length ?? const Duration(seconds: 5)) + const Duration(seconds: 3)),
      ]);
    } catch (e) {
      // A missing clip is skipped, never a crash; the file tests make it unreachable.
      debugPrint('clip: skipped $asset ($e)');
    } finally {
      if (generation == _generation) {
        _playing = null;
        await _player.stop();
      }
      if (!done.isCompleted) done.complete();
    }
  }

  Future<void> stop() async {
    _generation++;
    final p = _playing;
    _playing = null;
    if (p != null && !p.isCompleted) p.complete();
    await _player.stop();
  }

  Future<void> dispose() => _player.dispose();
}
