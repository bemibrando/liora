import 'dart:math';

import 'package:flutter/widgets.dart';

import '../audio/voice_out.dart';
import '../engine/beat.dart';
import '../engine/lesson_repository.dart';
import '../engine/palette.dart';
import '../engine/script_compiler.dart';
import '../engine/session_runner.dart';
import '../layout/placement_engine.dart';
import '../progress/progress_service.dart';
import 'celebration.dart';
import 'shape_painter.dart';

/// Plays the current lesson session for one child. Any tap anywhere is
/// input. The way to the grown-ups is the ⚙ and the v6 gate on the child
/// screens (ADR-003 §3); the class has no gate of its own.
class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.lessons,
    required this.progress,
    required this.voice,
    this.random,
  });

  final LessonRepository lessons;
  final ProgressService progress;
  final VoiceOut voice;
  final Random? random;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> with WidgetsBindingObserver {
  static const _background = Color(0xFFFFF8EC);

  late final Random _random = widget.random ?? Random();
  SessionRunner? _runner;
  Palette? _palette;
  Size _size = Size.zero;
  EdgeInsets _insets = EdgeInsets.zero;
  int _bootToken = 0;
  bool _disposed = false;
  bool _appPaused = false;

  final _ripples = <(int, Offset)>[];
  int _rippleId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startSession();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _size = MediaQuery.sizeOf(context);
    _insets = MediaQuery.paddingOf(context);
    _runner?.resize(_size, _insets);
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _dropRunner();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final r = _runner;
    if (state == AppLifecycleState.resumed) {
      _appPaused = false;
      if (r != null && r.state.value.completed && !r.state.value.isSpeaking) {
        _startSession(); // the finished session stays finished; play the next one
      } else {
        r?.resume();
      }
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _appPaused = true;
      r?.pause();
    }
  }

  // --- session ---

  Future<void> _startSession() async {
    final token = ++_bootToken;
    _dropRunner();
    final palette = await widget.lessons.palette();
    final session = await widget.progress.startSession();
    final lesson = await widget.lessons.load(session.lessonId);
    final beats = ScriptCompiler(palette).compile(lesson, session.setup);
    if (_disposed || token != _bootToken) return;
    final runner = SessionRunner(
      beats,
      const PlacementEngine(),
      widget.voice,
      sessionSeed: _random.nextInt(1 << 31),
      size: _size,
      insets: _insets,
      onCompleted: widget.progress.completeSession,
    );
    runner.state.addListener(_onSessionChanged);
    setState(() {
      _palette = palette;
      _runner = runner;
    });
    runner.start();
    if (_appPaused) runner.pause();
  }

  void _dropRunner() {
    final r = _runner;
    if (r == null) return;
    _runner = null;
    r.state.removeListener(_onSessionChanged);
    if (r.state.value.isSpeaking) widget.voice.stop();
    r.dispose();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  void _onTap(TapUpDetails d) {
    _runner?.tap();
    setState(() => _ripples.add((_rippleId++, d.localPosition)));
  }

  // --- drawing ---

  Color _color(String name) => Color(_palette?.argbOf(name) ?? 0xFF9E9E9E);

  @override
  Widget build(BuildContext context) {
    final s = _runner?.state.value;
    final safe = PlacementEngine.safeArea(_size, _insets);
    final introSide = min(safe.width, safe.height) * 0.8;
    final introBox = Rect.fromCenter(
      center: safe.center,
      width: min(introSide, PlacementEngine.capFor(_size) * 1.4),
      height: min(introSide, PlacementEngine.capFor(_size) * 1.4),
    );

    return GestureDetector(
      key: const Key('lesson-canvas'),
      behavior: HitTestBehavior.opaque,
      onTapUp: _onTap,
      child: ColoredBox(
        color: _background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (s?.intro case final ShowColor intro)
              Positioned.fromRect(
                key: ValueKey('intro-color-${intro.color}'),
                rect: introBox,
                child: _PopIn(child: CustomPaint(painter: SplashPainter(_color(intro.color)))),
              ),
            if (s?.intro case final ShowShape intro)
              Positioned.fromRect(
                key: ValueKey('intro-shape-${intro.shape}'),
                rect: introBox,
                child: _PopIn(
                    child: CustomPaint(painter: ShapePainter(intro.shape, _color(intro.color)))),
              ),
            if (s != null)
              for (final (i, shape) in s.shapesOnScreen.indexed)
                Positioned.fromRect(
                  key: ValueKey('shape-$i'),
                  rect: shape.rect,
                  child: _PopIn(
                      child: CustomPaint(painter: ShapePainter(shape.shape, _color(shape.color)))),
                ),
            for (final (id, at) in _ripples)
              _Ripple(
                key: ValueKey('ripple-$id'),
                at: at,
                onDone: () => setState(() => _ripples.removeWhere((r) => r.$1 == id)),
              ),
            if (s != null && s.completed)
              Celebration(
                key: const ValueKey('celebration'),
                colors: [
                  for (final c in const ['red', 'blue', 'yellow', 'green', 'purple', 'orange']) _color(c)
                ],
                seed: s.beatIndex,
              ),
          ],
        ),
      ),
    );
  }
}

/// A shape grows in with a little bounce when it appears.
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.2, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: Curves.elasticOut,
        builder: (context, v, child) => Transform.scale(scale: v, child: child),
        child: child,
      );
}

/// A soft ring where the finger touched, so every tap gets feedback.
class _Ripple extends StatelessWidget {
  const _Ripple({super.key, required this.at, required this.onDone});
  final Offset at;
  final VoidCallback onDone;

  static const _max = 90.0;

  @override
  Widget build(BuildContext context) => Positioned(
        left: at.dx - _max / 2,
        top: at.dy - _max / 2,
        width: _max,
        height: _max,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 450),
            onEnd: onDone,
            builder: (context, t, _) => CustomPaint(painter: _RipplePainter(t)),
          ),
        ),
      );
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      size.center(Offset.zero),
      size.width / 2 * (0.3 + 0.7 * t),
      Paint()
        ..color = const Color(0xFF90A4AE).withValues(alpha: 0.5 * (1 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t;
}
