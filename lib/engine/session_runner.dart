import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../audio/voice_out.dart';
import '../layout/placement_engine.dart';
import '../phrases/phrase_request.dart';
import 'beat.dart';

class ShapeOnScreen {
  const ShapeOnScreen({required this.shape, required this.color, required this.rect});
  final String shape;
  final String color;
  final Rect rect;

  @override
  String toString() => 'ShapeOnScreen($color $shape at $rect)';
}

/// An immutable snapshot of a session, for drawing.
class SessionState {
  const SessionState({
    this.beatIndex = 0,
    this.shapesOnScreen = const [],
    this.intro,
    this.isSpeaking = false,
    this.waitingForTap = false,
    this.completed = false,
    this.size = Size.zero,
    this.insets = EdgeInsets.zero,
  });

  final int beatIndex;
  final List<ShapeOnScreen> shapesOnScreen;

  /// The color or shape being introduced ([ShowColor] or [ShowShape]), if any.
  final Visual? intro;
  final bool isSpeaking;
  final bool waitingForTap;

  /// True from the moment the celebration starts.
  final bool completed;
  final Size size;
  final EdgeInsets insets;

  SessionState copyWith({
    int? beatIndex,
    List<ShapeOnScreen>? shapesOnScreen,
    Visual? Function()? intro,
    bool? isSpeaking,
    bool? waitingForTap,
    bool? completed,
    Size? size,
    EdgeInsets? insets,
  }) =>
      SessionState(
        beatIndex: beatIndex ?? this.beatIndex,
        shapesOnScreen: shapesOnScreen ?? this.shapesOnScreen,
        intro: intro != null ? intro() : this.intro,
        isSpeaking: isSpeaking ?? this.isSpeaking,
        waitingForTap: waitingForTap ?? this.waitingForTap,
        completed: completed ?? this.completed,
        size: size ?? this.size,
        insets: insets ?? this.insets,
      );
}

/// Plays one session: walks the beats, speaks one line at a time and turns
/// taps into progress (ADR-001 §2, step 4).
///
/// - A tap counts only when the current beat waits for a tap and no line is
///   playing. Other taps are dropped, never queued, and never fail anything.
/// - After [idleReprompt] without a tap, the voice gently invites again, then
///   every [repromptEvery], at most [maxReprompts] times. Nothing ever ends
///   or is lost while waiting.
/// - [sessionSeed] decides shape positions only.
class SessionRunner {
  SessionRunner(
    List<Beat> beats,
    this.placement,
    this.voice, {
    required this.sessionSeed,
    required Size size,
    EdgeInsets insets = EdgeInsets.zero,
    this.onCompleted,
    this.idleReprompt = const Duration(seconds: 8),
    this.repromptEvery = const Duration(seconds: 15),
    this.maxReprompts = 3,
  })  : beats = List.unmodifiable(beats),
        _state = ValueNotifier(SessionState(size: size, insets: insets)) {
    // Which round each AddShape belongs to, and how many shapes that round adds.
    var round = -1;
    for (var i = 0; i < this.beats.length; i++) {
      final v = this.beats[i].visual;
      if (v is Clear || round < 0) {
        round++;
        _roundSize.add(0);
      }
      _roundOf.add(round);
      if (v is AddShape) _roundSize[round]++;
    }
  }

  final List<Beat> beats;
  final PlacementEngine placement;
  final VoiceOut voice;
  final int sessionSeed;
  final void Function()? onCompleted;
  final Duration idleReprompt;
  final Duration repromptEvery;
  final int maxReprompts;

  final ValueNotifier<SessionState> _state;
  final _roundOf = <int>[];
  final _roundSize = <int>[];

  ValueListenable<SessionState> get state => _state;

  bool _started = false, _disposed = false, _paused = false;
  bool _completedFired = false;

  /// Increases with every line, so a late "finished" from an old line is ignored.
  int _lineToken = 0;
  bool _afterVoicePending = false;
  PhraseRequest? _currentLine, _interrupted;
  Timer? _idleTimer;
  int _reprompts = 0;

  /// Positions of the current round, filled as shapes are added.
  List<Rect>? _roundSlots;
  int _roundIndex = -1;

  void start() {
    if (_started || _disposed) return;
    _started = true;
    _enter(0);
  }

  /// A tap anywhere on the screen.
  void tap() {
    final s = _state.value;
    if (_disposed || _paused || !s.waitingForTap || s.isSpeaking) return;
    _cancelIdle();
    _reprompts = 0;
    _set(s.copyWith(waitingForTap: false));
    _enter(s.beatIndex + 1);
  }

  /// The line that is playing has finished. Normally called by the runner
  /// itself when [VoiceOut.say] completes.
  void voiceFinished() => _onLineDone(_lineToken);

  /// Screen size or system insets changed (e.g. rotation). Shapes of the
  /// current round are laid out again with the same seed and count.
  void resize(Size size, EdgeInsets insets) {
    if (_disposed) return;
    final s = _state.value;
    if (s.size == size && s.insets == insets) return;
    var shapes = s.shapesOnScreen;
    if (_roundIndex >= 0 && _roundSlots != null) {
      _roundSlots = _placeRound(_roundIndex, size, insets);
      shapes = [
        for (var i = 0; i < shapes.length; i++)
          ShapeOnScreen(shape: shapes[i].shape, color: shapes[i].color, rect: _roundSlots![i]),
      ];
    }
    _set(s.copyWith(size: size, insets: insets, shapesOnScreen: shapes));
  }

  /// Holds the session (parent menu open, app in the background): stops the
  /// voice and the gentle re-invites, and ignores taps until resumed.
  void pause() {
    if (_disposed || _paused) return;
    _paused = true;
    _cancelIdle();
    if (_state.value.isSpeaking) {
      // Cut the line short and say it again from the start on resume.
      _interrupted = _currentLine;
      _lineToken++;
      _set(_state.value.copyWith(isSpeaking: false));
      voice.stop();
    }
  }

  void resume() {
    if (_disposed || !_paused) return;
    _paused = false;
    final again = _interrupted;
    _interrupted = null;
    if (again != null) {
      _speak(again);
    } else if (_afterVoicePending) {
      _afterVoicePending = false;
      _afterVoice();
    } else if (_state.value.waitingForTap) {
      _armIdle();
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelIdle();
    _lineToken++;
    _state.dispose();
  }

  // --- internals ---

  void _set(SessionState s) {
    if (!_disposed) _state.value = s;
  }

  void _enter(int index) {
    if (_disposed || index >= beats.length) return;
    final beat = beats[index];
    var s = _state.value.copyWith(beatIndex: index, waitingForTap: false);

    switch (beat.visual) {
      case ShowColor() || ShowShape():
        s = s.copyWith(intro: () => beat.visual);
      case Clear():
        _roundIndex = _roundOf[index];
        _roundSlots = null;
        s = s.copyWith(intro: () => null, shapesOnScreen: const []);
      case AddShape(:final shape, :final color):
        final round = _roundOf[index];
        if (round != _roundIndex || _roundSlots == null) {
          _roundIndex = round;
          _roundSlots = _placeRound(round, s.size, s.insets);
        }
        final i = s.shapesOnScreen.length;
        if (i < _roundSlots!.length) {
          s = s.copyWith(intro: () => null, shapesOnScreen: [
            ...s.shapesOnScreen,
            ShapeOnScreen(shape: shape, color: color, rect: _roundSlots![i]),
          ]);
        }
      case Celebrate():
        s = s.copyWith(completed: true);
      case HighlightShape() || Mix() || null:
        break;
    }
    _set(s);

    if (beat.visual is Celebrate && !_completedFired) {
      _completedFired = true;
      onCompleted?.call();
    }
    if (_disposed) return;

    final line = beat.phrase;
    if (line != null) {
      _speak(line);
    } else {
      _afterVoice();
    }
  }

  void _speak(PhraseRequest line) {
    final token = ++_lineToken;
    _currentLine = line;
    _set(_state.value.copyWith(isSpeaking: true));
    Future<void> done;
    try {
      done = voice.say(line);
    } catch (_) {
      done = Future.value();
    }
    // A failed clip must never stop the lesson.
    done.then((_) => _onLineDone(token), onError: (_) => _onLineDone(token));
  }

  void _onLineDone(int token) {
    if (_disposed || token != _lineToken || !_state.value.isSpeaking) return;
    _set(_state.value.copyWith(isSpeaking: false));
    if (_paused) {
      _afterVoicePending = true;
    } else {
      _afterVoice();
    }
  }

  /// The current beat's line (if any) is over: move on or wait for a tap.
  void _afterVoice() {
    final s = _state.value;
    if (s.waitingForTap) {
      _armIdle(); // a re-invite finished; keep waiting
      return;
    }
    if (beats[s.beatIndex].advance == Advance.onTap) {
      _set(s.copyWith(waitingForTap: true));
      _armIdle();
    } else {
      _enter(s.beatIndex + 1);
    }
  }

  void _armIdle() {
    _cancelIdle();
    if (_paused || _disposed || _reprompts >= maxReprompts) return;
    _idleTimer = Timer(_reprompts == 0 ? idleReprompt : repromptEvery, () {
      final s = _state.value;
      if (_disposed || _paused || !s.waitingForTap || s.isSpeaking) return;
      _reprompts++;
      _speak(const PhraseRequest(PhraseStyle.reprompt));
    });
  }

  void _cancelIdle() {
    _idleTimer?.cancel();
    _idleTimer = null;
  }

  List<Rect> _placeRound(int round, Size size, EdgeInsets insets) => placement.place(
      size, insets, max(1, _roundSize[round]), Random(sessionSeed * 7919 + round * 104729));
}
