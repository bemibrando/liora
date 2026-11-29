import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../engine/assets.dart';
import '../phrases/phrase_renderer.dart';
import '../phrases/phrase_request.dart';
import 'voice_out.dart';

/// Plays bundled clips (`assets/audio/<lang>/<key>.m4a`) with one player,
/// strictly one after another, so two lines can never overlap (ADR-001 §5).
/// The celebration line is preceded by a short jingle on the same player.
class JustAudioVoiceOut implements VoiceOut {
  JustAudioVoiceOut(this._read);

  static const celebrationJingle = 'assets/audio/sfx/celebrate.m4a';

  final AssetReader _read;
  final AudioPlayer _player = AudioPlayer();
  PhraseRenderer? _renderer;
  Future<void> _queue = Future.value();
  Completer<void>? _stopSignal;
  int _generation = 0;

  static Future<void> configureSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
  }

  Future<void> setLanguage(String lang) async {
    _renderer = await PhraseRenderer.load(lang, _read);
  }

  @override
  Future<void> say(PhraseRequest line) {
    final generation = _generation;
    final done = _queue.then((_) async {
      if (generation != _generation) return; // stopped before it started
      final renderer = _renderer;
      if (renderer == null) return;
      try {
        if (line.style == PhraseStyle.celebrate) await _play(celebrationJingle, generation);
        if (generation != _generation) return;
        await _play(renderer.render(line).assetPath, generation);
      } catch (e) {
        // A missing clip is skipped, never a crash; the build check makes it unreachable.
        debugPrint('voice: skipped $line ($e)');
      }
    });
    _queue = done;
    return done;
  }

  Future<void> _play(String asset, int generation) async {
    final stop = _stopSignal = Completer<void>();
    final length = await _player.setAsset(asset);
    if (generation != _generation) return;
    final finished = _player.processingStateStream
        .firstWhere((s) => s == ProcessingState.completed);
    unawaited(_player.play());
    await Future.any([
      finished,
      stop.future,
      // Safety net: never wait forever for a completion event.
      Future<void>.delayed((length ?? const Duration(seconds: 5)) + const Duration(seconds: 3)),
    ]);
    await _player.stop();
  }

  @override
  Future<void> stop() async {
    _generation++;
    final s = _stopSignal;
    if (s != null && !s.isCompleted) s.complete();
    await _player.stop();
  }

  Future<void> dispose() => _player.dispose();
}
