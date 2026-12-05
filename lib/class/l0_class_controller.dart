import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout, kTouchSlop;
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';

import '../audio/clip_out.dart';
import '../progress/progress_service.dart';
import 'age_band.dart';
import 'l0_lesson.dart';

/// Fixed timings of the class, from the board-approved plan (`l0-class-plan`,
/// LIO-19) and preview v6 screen 7. They are teaching rules, not style tokens.
abstract final class ClassTimings {
  /// A side tap this soon after a step starts is ignored (AC-L0-2).
  static const sideTapGuard = Duration(milliseconds: 600);

  /// A press longer than this is not a quick tap.
  static const quickTapMax = kLongPressTimeout;

  /// The opening music moves on by itself (2–3 s).
  static const opening = Duration(milliseconds: 2500);

  /// The celebration moves on by itself (~3 s).
  static const celebration = Duration(seconds: 3);

  /// From the sticker to home (~2 s).
  static const stickerToHome = Duration(seconds: 2);

  /// The counted shapes stay at least this long after the total starts (~1.5 s).
  static const totalHold = Duration(milliseconds: 1500);

  /// The shapes fade away before the next step.
  static const clear = Duration(milliseconds: 800);
}

/// The praise lines; one is played per class.
const praiseClips = [
  'praise.01', 'praise.02', 'praise.03', 'praise.04',
  'praise.05', 'praise.06', 'praise.07', 'praise.08',
];

/// Counting voice keys: `cnt.n.<k>` for each touch, `tot.<n>` for the total.
String countClip(int k) => 'cnt.n.$k';
String totalClip(int n) => 'tot.$n';

/// Where a count step is on its way to the next step.
enum CountPhase { touching, number, total, clearing }

/// Runs one class of a class lesson (L0) on its own clock and timers: which
/// step is on screen, side taps, counting, help, and saving the completed
/// class. The widget only draws [step] and forwards touches.
class L0ClassController extends ChangeNotifier {
  L0ClassController({
    required this.lesson,
    required this.progress,
    required this.clips,
    required this.lang,
    required this.band,
    required this.clock,
    required this.random,
    required this.onHome,
  }) : _counts = {for (final s in lesson.steps) s.number: _MutableCounts()};

  final L0Lesson lesson;
  final ProgressService progress;
  final ClipOut clips;
  final String lang;
  final AgeBand band;
  final Clock clock;
  final Random random;
  final VoidCallback onHome;

  final Map<int, _MutableCounts> _counts;
  final _timers = <Timer>[];
  final _downs = <int, (Offset, DateTime)>{};

  /// Bumped on every step entry, pause and dispose, so a callback from an
  /// earlier visit of a step does nothing.
  int _visit = 0;
  bool _disposed = false;
  bool _paused = false;

  int _index = 0;
  DateTime _stepStartedAt = DateTime.fromMillisecondsSinceEpoch(0);

  L0Step get step => lesson.steps[_index];

  /// Help on a tap-to-advance step: the right edge glows.
  bool glow = false;

  /// Help on a count step: the next spot has a sun halo.
  bool halo = false;

  /// Shapes on a count step (0 to `countTo`).
  int circles = 0;
  CountPhase countPhase = CountPhase.touching;

  /// Seed of this count visit's spots: the same seed gives the same spots,
  /// and each visit of a count step draws new ones.
  int spotSeed = 0;

  /// The calendar's "today": the local date when the calendar step started.
  DateTime? calendarDay;
  bool stickerPlaced = false;

  /// The praise line chosen for this class.
  late final String praise = praiseClips[random.nextInt(praiseClips.length)];

  /// Per-step help and back-tap counts, saved with the completed class.
  Map<int, StepCounts> get stepCounts =>
      {for (final e in _counts.entries) e.key: e.value.freeze()};

  /// Starts the class at step 1. A class never resumes.
  void start() {
    unawaited(progress.startSession());
    _enter(0);
  }

  // --- steps --------------------------------------------------------------

  void _enter(int index) {
    if (_disposed) return;
    _visit++;
    _cancelTimers();
    unawaited(clips.stop());
    _index = index;
    _stepStartedAt = clock.now();
    glow = halo = false;
    _lineDone = false;
    circles = 0;
    countPhase = CountPhase.touching;
    if (step.kind == L0StepKind.count) spotSeed = random.nextInt(1 << 31);
    if (step.kind == L0StepKind.calendar) calendarDay = _localDate(clock.now());
    notifyListeners();
    // The step's sound starts once the step is on screen.
    final visit = _visit;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (visit == _visit && !_disposed && !_paused) _begin(visit);
      })
      ..ensureVisualUpdate();
  }

  void _begin(int visit) {
    final s = step;
    if (s.music != null) unawaited(clips.play(s.music!, lang: lang));
    switch (s.kind) {
      case L0StepKind.music:
        _after(ClassTimings.opening, _next);
      case L0StepKind.color || L0StepKind.shape:
        _say(s.clip!, visit, then: () {
          _lineDone = true;
          _armHelp();
        });
      case L0StepKind.count:
        _armHelp();
      case L0StepKind.celebration:
        _say(praise, visit);
        _after(ClassTimings.celebration, _next);
      case L0StepKind.calendar:
        if (s.clip != null) _say(s.clip!, visit);
    }
    notifyListeners();
  }

  void _next() {
    if (_index + 1 < lesson.steps.length) _enter(_index + 1);
  }

  /// Plays a voice line; [then] runs when it ends, if the step is still the same visit.
  void _say(String clip, int visit, {VoidCallback? then}) {
    clips.play(clip, lang: lang).then((_) {
      if (visit == _visit && !_disposed && !_paused) then?.call();
    });
  }

  void _after(Duration d, VoidCallback f) {
    final visit = _visit;
    _timers.add(Timer(d, () {
      if (visit == _visit && !_disposed) f();
    }));
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  // --- help ---------------------------------------------------------------

  Timer? _helpTimer;

  /// The step's own line has ended once (help is counted from then).
  bool _lineDone = false;

  /// Help comes once after [AgeBand.helpAfter] with no touch; a touch re-arms it.
  void _armHelp() {
    _helpTimer?.cancel();
    final s = step;
    if (!s.isTapStep && s.kind != L0StepKind.count) return;
    final visit = _visit;
    final t = _helpTimer = Timer(band.helpAfter, () {
      if (visit != _visit || _disposed) return;
      _counts[s.number]!.idleHelp++;
      if (s.kind == L0StepKind.count) {
        halo = true;
      } else {
        glow = true;
        _say(s.clip!, visit);
      }
      notifyListeners();
    });
    _timers.add(t);
  }

  void _endHelp() {
    _helpTimer?.cancel();
    if (glow || halo) {
      glow = halo = false;
      notifyListeners();
    }
  }

  // --- touches ------------------------------------------------------------

  /// Any finger down. On a count step this is the count touch.
  void pointerDown(int pointer, Offset at) {
    if (_disposed || _paused) return;
    _downs[pointer] = (at, clock.now());
    if (step.isTapStep) {
      _endHelp();
      if (_lineDone) _armHelp();
    }
    if (step.kind == L0StepKind.count) _countTouch();
  }

  /// A finger lifted at [at] on a screen [width] wide. A quick tap (short
  /// and still) on the left or right half is a side tap.
  void pointerUp(int pointer, Offset at, double width) {
    final down = _downs.remove(pointer);
    if (down == null || _disposed || _paused) return;
    final (from, downAt) = down;
    final now = clock.now();
    final quick = now.difference(downAt) <= ClassTimings.quickTapMax && (at - from).distance <= kTouchSlop;
    if (!quick) return;
    if (now.difference(_stepStartedAt) < ClassTimings.sideTapGuard) return;
    final s = step;
    switch (at.dx < width / 2 ? s.left : s.right) {
      case Side.next:
        _next();
      case Side.back:
        _counts[s.number]!.backTaps++;
        _enter(_index - 1);
      case Side.nothing || Side.off:
        break;
    }
  }

  void pointerCancel(int pointer) => _downs.remove(pointer);

  void _countTouch() {
    final s = step;
    if (countPhase != CountPhase.touching || circles >= s.countTo!) return;
    _endHelp();
    circles++;
    countPhase = CountPhase.number;
    final visit = _visit;
    final k = circles;
    notifyListeners();
    _say(countClip(k), visit, then: () {
      if (k < s.countTo!) {
        countPhase = CountPhase.touching;
        _armHelp();
        notifyListeners();
        return;
      }
      countPhase = CountPhase.total;
      final totalAt = clock.now();
      notifyListeners();
      _say(totalClip(s.countTo!), visit, then: () {
        final left = ClassTimings.totalHold - clock.now().difference(totalAt);
        _after(left.isNegative ? Duration.zero : left, () {
          countPhase = CountPhase.clearing;
          circles = 0;
          notifyListeners();
          _after(ClassTimings.clear, _next);
        });
      });
    });
  }

  /// Touching today on the calendar: the sticker is placed and the class is
  /// saved as completed in the same write; home about 2 s later.
  void touchToday() {
    if (_disposed || _paused || stickerPlaced || step.kind != L0StepKind.calendar) return;
    stickerPlaced = true;
    unawaited(clips.stop());
    _visit++; // the calendar line must not trigger anything now
    notifyListeners();
    unawaited(progress.completeSession(stickerDay: calendarDay, steps: stepCounts));
    _after(ClassTimings.stickerToHome, onHome);
  }

  // --- app lifecycle ------------------------------------------------------

  /// The app went to the background: everything stops.
  void pause() {
    if (_disposed || _paused) return;
    _paused = true;
    _visit++;
    _cancelTimers();
    _downs.clear();
    unawaited(clips.stop());
  }

  /// Back from the background: the step starts again from its beginning. A
  /// placed sticker still goes home.
  void resume() {
    if (_disposed || !_paused) return;
    _paused = false;
    if (stickerPlaced) {
      _after(ClassTimings.stickerToHome, onHome);
    } else {
      _enter(_index);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _visit++;
    _cancelTimers();
    unawaited(clips.stop());
    super.dispose();
  }

  static DateTime _localDate(DateTime t) {
    final l = t.toLocal();
    return DateTime(l.year, l.month, l.day);
  }
}

class _MutableCounts {
  int idleHelp = 0;
  int backTaps = 0;
  StepCounts freeze() => StepCounts(idleHelpCount: idleHelp, backTapCount: backTaps);
}
