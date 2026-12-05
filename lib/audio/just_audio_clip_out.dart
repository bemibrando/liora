import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../screens/clip_out.dart';

/// Plays the bundled clips of the v6 screens (contract v6: clip id =
/// LIO-62 voice key, `assets/audio/<lang>/<clipId>.m4a`; `sfx.<name>` is
/// `assets/audio/sfx/<name>.m4a`). One player, so clips never overlap.
class JustAudioClipOut implements ClipOut {
  JustAudioClipOut({required Future<double> Function() sfxVolume}) : _sfxVolume = sfxVolume;

  final Future<double> Function() _sfxVolume;
  final AudioPlayer _player = AudioPlayer();
  Completer<void>? _current;

  static String assetFor(String clipId, String lang) => clipId.startsWith('sfx.')
      ? 'assets/audio/sfx/${clipId.substring(4)}.m4a'
      : 'assets/audio/$lang/$clipId.m4a';

  @override
  Future<void> play(String clipId, {required String lang}) async {
    await stop();
    final done = _current = Completer<void>();
    try {
      await _player.setVolume(clipId.startsWith('sfx.') ? await _sfxVolume() : 1.0);
      final length = await _player.setAsset(assetFor(clipId, lang));
      if (done.isCompleted) return;
      final finished = _player.processingStateStream.firstWhere((s) => s == ProcessingState.completed);
      unawaited(_player.play());
      await Future.any([
        finished,
        done.future,
        // Never wait forever for a completion event.
        Future<void>.delayed((length ?? const Duration(seconds: 5)) + const Duration(seconds: 3)),
      ]);
    } catch (e) {
      // A missing clip is skipped, never a crash; the content tests keep them present.
      debugPrint('clip: skipped $clipId ($lang): $e');
    } finally {
      if (!done.isCompleted) done.complete();
    }
  }

  @override
  Future<void> stop() async {
    final c = _current;
    if (c != null && !c.isCompleted) c.complete();
    await _player.stop();
  }

  Future<void> dispose() => _player.dispose();
}
