import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../audio/audio.dart';
import '../class/class.dart';
import '../engine/engine.dart';
import '../progress/progress.dart';
import 'lesson_screen.dart';
import 'parent_menu.dart';

/// TEMPORARY, deliberately unstyled home (CTO, LIO-48): one Start area that
/// opens the current class, until Teo's v6 child home (LIO-59 phase 1)
/// replaces it. It uses the class logic Teo's home will use:
/// [ProgressService.currentLesson], [ProgressService.restUntil] and
/// [L0ClassScreen]. Holding the top-left corner for 3 s opens the existing
/// parent menu (language, hidden reset) so testers can replay L0.
class TempHome extends StatefulWidget {
  const TempHome({
    super.key,
    required this.lessons,
    required this.progress,
    required this.voice,
    required this.clips,
    this.onLanguageChanged,
  });

  final LessonRepository lessons;
  final ProgressService progress;
  final VoiceOut voice;
  final ClipOut clips;
  final Future<void> Function(String lang)? onLanguageChanged;

  @override
  State<TempHome> createState() => _TempHomeState();
}

enum _Screen { home, l0, lesson }

class _TempHomeState extends State<TempHome> with WidgetsBindingObserver {
  static const _plain = Color(0xFFFFFFFF);
  static const _mark = Color(0xFF000000);

  _Screen _screen = _Screen.home;
  L0Lesson? _l0;
  String _lang = 'en';
  bool _resting = false;
  Timer? _refresh;

  bool _menuOpen = false;
  bool _resetDone = false;
  Map<String, String> _strings = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) => _check());
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final resting = await widget.progress.restUntil() != null;
    final lang = await widget.progress.language();
    if (!mounted) return;
    setState(() {
      _resting = resting;
      _lang = lang;
    });
  }

  Future<void> _start() async {
    if (_resting || _screen != _Screen.home) return;
    final lesson = await widget.progress.currentLesson();
    if (lesson == 'L0') {
      _l0 ??= await L0Lesson.load(widget.lessons.read);
      if (mounted) setState(() => _screen = _Screen.l0);
    } else {
      if (mounted) setState(() => _screen = _Screen.lesson);
    }
  }

  void _home() {
    setState(() => _screen = _Screen.home);
    _check();
  }

  Future<void> _openMenu() async {
    Map<String, String> strings = const {};
    try {
      strings = (jsonDecode(await widget.lessons.read('assets/i18n/$_lang/ui.json')) as Map)
          .cast<String, String>();
    } catch (_) {
      // The menu still works with language names only.
    }
    if (!mounted) return;
    setState(() {
      _strings = strings;
      _menuOpen = true;
      _resetDone = false;
    });
  }

  Future<void> _chooseLanguage(String lang) async {
    await widget.progress.setLanguage(lang);
    await widget.onLanguageChanged?.call(lang);
    setState(() => _menuOpen = false);
    await _check();
  }

  Future<void> _reset() async {
    await widget.progress.reset();
    if (mounted) setState(() => _resetDone = true);
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    switch (_screen) {
      case _Screen.l0:
        return L0ClassScreen(
          lesson: _l0!,
          progress: widget.progress,
          clips: widget.clips,
          lang: _lang,
          band: AgeBand.toddler, // L0 is for ages 1.5–3; profiles come later
          clock: const SystemClock(),
          random: Random(),
          onHome: _home,
        );
      case _Screen.lesson:
        return LessonScreen(
          lessons: widget.lessons,
          progress: widget.progress,
          voice: widget.voice,
          onLanguageChanged: widget.onLanguageChanged,
        );
      case _Screen.home:
        return ColoredBox(
          color: _plain,
          child: Stack(children: [
            Center(
              child: GestureDetector(
                key: const Key('temp-start'),
                behavior: HitTestBehavior.opaque,
                onTap: _start,
                child: SizedBox.square(
                  dimension: 240,
                  child: CustomPaint(painter: _PlayMark(_resting ? _mark.withValues(alpha: 0.2) : _mark)),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              width: 80,
              height: 80,
              child: HoldDetector(duration: const Duration(seconds: 3), onHeld: _openMenu),
            ),
            if (_menuOpen)
              Positioned.fill(
                child: ParentMenu(
                  strings: _strings,
                  language: _lang,
                  onLanguage: _chooseLanguage,
                  onReset: _reset,
                  onClose: () => setState(() => _menuOpen = false),
                  resetDone: _resetDone,
                ),
              ),
          ]),
        );
    }
  }
}

/// A plain play triangle (no text, no style).
class _PlayMark extends CustomPainter {
  const _PlayMark(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(s.width * 0.3, s.height * 0.2)
      ..lineTo(s.width * 0.8, s.height * 0.5)
      ..lineTo(s.width * 0.3, s.height * 0.8)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PlayMark old) => old.color != color;
}
