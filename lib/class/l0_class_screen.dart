import 'dart:math';

import 'package:flutter/widgets.dart';

import '../audio/clip_out.dart';
import '../progress/progress_service.dart';
import '../style/tokens.dart';
import 'age_band.dart';
import 'l0_art.dart';
import 'l0_class_controller.dart';
import 'l0_layout.dart';
import 'l0_lesson.dart';

/// One class of Lesson 0, from Start to the sticker (preview v6 screen 7).
/// It always starts at step 1 and never resumes a class. [onHome] is called
/// once, about 2 s after the sticker is placed.
class L0ClassScreen extends StatefulWidget {
  const L0ClassScreen({
    super.key,
    required this.lesson,
    required this.progress,
    required this.clips,
    required this.lang,
    required this.band,
    required this.clock,
    required this.random,
    required this.onHome,
  });

  final L0Lesson lesson;
  final ProgressService progress;
  final ClipOut clips;
  final String lang;
  final AgeBand band;
  final Clock clock;

  /// Places the count circles and picks the praise line.
  final Random random;
  final VoidCallback onHome;

  @override
  State<L0ClassScreen> createState() => _L0ClassScreenState();
}

class _L0ClassScreenState extends State<L0ClassScreen> with WidgetsBindingObserver {
  late L0ClassController _c;
  Set<String> _stickers = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startClass();
  }

  /// A new class, at step 1.
  void _startClass() {
    _c = L0ClassController(
      lesson: widget.lesson,
      progress: widget.progress,
      clips: widget.clips,
      lang: widget.lang,
      band: widget.band,
      clock: widget.clock,
      random: widget.random,
      onHome: () => widget.onHome(),
    )..addListener(_changed);
    _c.start();
    final progress = widget.progress;
    progress.stickerDays().then((d) {
      if (mounted && widget.progress == progress) setState(() => _stickers = d);
    });
  }

  @override
  void didUpdateWidget(L0ClassScreen old) {
    super.didUpdateWidget(old);
    // Another lesson, record or player is another class: it starts at step 1.
    if (old.lesson != widget.lesson || old.progress != widget.progress || old.clips != widget.clips) {
      _c
        ..removeListener(_changed)
        ..dispose();
      _stickers = const {};
      _startClass();
    }
  }

  void _changed() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden || AppLifecycleState.detached:
        _c.pause();
      case AppLifecycleState.resumed:
        _c.resume();
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      final layout = L0Layout(size);
      final step = _c.step;
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _c.pointerDown(e.pointer, e.localPosition),
        onPointerUp: (e) => _c.pointerUp(e.pointer, e.localPosition, size.width),
        onPointerCancel: (e) => _c.pointerCancel(e.pointer),
        child: KeyedSubtree(
          key: Key('l0-step-${step.number}'),
          child: SizedBox.fromSize(
            size: size,
            child: switch (step.kind) {
              L0StepKind.music => _Opening(layout: layout),
              L0StepKind.color => _ColorStep(step: step, layout: layout, glow: _c.glow),
              L0StepKind.shape => _ShapeStep(step: step, layout: layout, glow: _c.glow),
              L0StepKind.count => _CountStep(c: _c, layout: layout),
              L0StepKind.celebration => _Celebration(layout: layout, shapes: _lastCountTo()),
              L0StepKind.calendar => _Calendar(
                  layout: layout,
                  day: _c.calendarDay!,
                  stickers: _stickers,
                  placed: _c.stickerPlaced,
                  onToday: _c.touchToday),
            },
          ),
        ),
      );
    });
  }

  int _lastCountTo() =>
      widget.lesson.steps.lastWhere((s) => s.kind == L0StepKind.count, orElse: () => widget.lesson.steps.first).countTo ?? 0;
}

// ---------------------------------------------------------------------------
// Pieces
// ---------------------------------------------------------------------------

/// Lesson content colours by name (learning colours, lesson content only).
Color learnColor(String? name) => switch (name) {
      'red' => LioraTokens.learnRed,
      'blue' => LioraTokens.learnBlue,
      'yellow' => LioraTokens.learnYellow,
      _ => LioraTokens.learnNeutral,
    };

class _Sky extends StatelessWidget {
  const _Sky(this.colors);
  final List<Color> colors;
  @override
  Widget build(BuildContext context) =>
      Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LioraTokens.gradient160(colors))));
}

class _Paint extends StatelessWidget {
  const _Paint(this.painter, {this.size});
  final CustomPainter painter;
  final Size? size;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: painter, size: size ?? Size.zero);
}

/// A gentle repeating scale (breathe 3 s, help pulse 1.8 s).
class _Loop extends StatefulWidget {
  const _Loop({required this.period, required this.child, this.from = 1.0, this.to = 1.02, this.fade = false});
  final Duration period;
  final double from, to;
  final bool fade;
  final Widget child;
  @override
  State<_Loop> createState() => _LoopState();
}

class _LoopState extends State<_Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: widget.period ~/ 2)..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = CurvedAnimation(parent: _a, curve: LioraTokens.easeSoft);
    return widget.fade
        ? FadeTransition(opacity: Tween(begin: widget.from, end: widget.to).animate(t), child: widget.child)
        : ScaleTransition(scale: Tween(begin: widget.from, end: widget.to).animate(t), child: widget.child);
  }
}

/// Pops in once (`--dur-pop`, `--ease-bounce`).
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;
  @override
  Widget build(BuildContext context) {
    final total = LioraTokens.durPop + delay;
    final start = delay.inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, t, child) {
        final local = t <= start ? 0.0 : (t - start) / (1 - start);
        return Transform.scale(scale: LioraTokens.easeBounce.transform(local), child: child);
      },
      child: child,
    );
  }
}

class _Character extends StatelessWidget {
  const _Character({required this.pose, required this.width});
  final CharacterPose pose;
  final double width;
  @override
  Widget build(BuildContext context) => KeyedSubtree(
        key: const Key('l0-character'),
        child: _Loop(
          period: const Duration(seconds: 3),
          child: _Paint(CharacterPainter(pose), size: Size(width, width)),
        ),
      );
}

/// The soft ground blob under the character.
class _Ground extends StatelessWidget {
  const _Ground({required this.rect});
  final Rect rect;
  @override
  Widget build(BuildContext context) => Positioned.fromRect(
        rect: rect,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: LioraTokens.surface.withValues(alpha: 0.6),
            borderRadius: BorderRadius.all(Radius.elliptical(rect.width / 2, rect.height / 2)),
          ),
        ),
      );
}

Widget _sparkle(double x, double y, double size) => Positioned(
      left: x,
      top: y,
      child: _Loop(
        period: const Duration(milliseconds: 1800),
        from: 0.4,
        to: 1,
        fade: true,
        child: _Paint(const SparklePainter(LioraTokens.sun400), size: Size(size, size)),
      ),
    );

/// Faint round arrows, only on a side that works.
List<Widget> _arrows(L0Step step, L0Layout l, {required Color disc, required Color mark}) => [
      for (final (left, side) in [(true, step.left), (false, step.right)])
        if (side == Side.next || side == Side.back)
          Positioned(
            left: left ? l.arrowInset : null,
            right: left ? null : l.arrowInset,
            top: (l.size.height - l.arrow) / 2,
            child: KeyedSubtree(
              key: Key(left ? 'l0-arrow-left' : 'l0-arrow-right'),
              child: _Paint(ArrowPainter(left: left, disc: disc, mark: mark), size: Size.square(l.arrow)),
            ),
          ),
    ];

/// Help on a tap step: the right edge glows in sun yellow.
Widget _edgeGlow(L0Layout l) => Positioned(
      key: const Key('l0-help-glow'),
      right: 0,
      top: 0,
      bottom: 0,
      width: l.glowWidth,
      child: _Loop(
        period: const Duration(milliseconds: 1800),
        from: 0.45,
        to: 0.9,
        fade: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [LioraTokens.sun400.withValues(alpha: 0), LioraTokens.sun400]),
          ),
        ),
      ),
    );

Widget _lessonCard(L0Layout l) => Positioned.fromRect(
      rect: l.card,
      child: const DecoratedBox(
        key: Key('l0-card'),
        decoration: BoxDecoration(
          color: LioraTokens.surface,
          borderRadius: BorderRadius.all(Radius.circular(LioraTokens.radiusSheet)),
          boxShadow: LioraTokens.shadowCard,
        ),
      ),
    );

// ---------------------------------------------------------------------------
// Steps
// ---------------------------------------------------------------------------

class _Opening extends StatelessWidget {
  const _Opening({required this.layout});
  final L0Layout layout;
  @override
  Widget build(BuildContext context) {
    final l = layout, w = l.size.width, h = l.size.height;
    final ch = l.tablet ? 280.0 : 240.0;
    final note = l.tablet ? 52.0 : 40.0;
    final groundW = l.tablet ? 380.0 : 300.0, groundH = l.tablet ? 80.0 : 68.0;
    final charTop = h / 2 - ch / 2 - LioraTokens.s3;
    return Stack(children: [
      const _Sky(LioraTokens.bgSunrise),
      for (final (x, y, delay) in [(0.3, 0.22, 0), (0.66, 0.18, 1), (0.25, 0.55, 2), (0.72, 0.5, 3)])
        Positioned(
          left: w * x - note / 2,
          top: h * y,
          child: _Loop(
            period: Duration(milliseconds: 2400 + delay * 300),
            from: 0.6,
            to: 1,
            fade: true,
            child: _Paint(const NotePainter(LioraTokens.purple500), size: Size.square(note)),
          ),
        ),
      _Ground(rect: Rect.fromLTWH((w - groundW) / 2, charTop + ch - groundH / 2, groundW, groundH)),
      Positioned(left: (w - ch) / 2, top: charTop, child: _Character(pose: CharacterPose.wave, width: ch)),
      _sparkle(w * 0.15, h * 0.14, 22),
      _sparkle(w * 0.8, h * 0.3, 18),
    ]);
  }
}

class _ColorStep extends StatelessWidget {
  const _ColorStep({required this.step, required this.layout, required this.glow});
  final L0Step step;
  final L0Layout layout;
  final bool glow;
  @override
  Widget build(BuildContext context) {
    final color = learnColor(step.color);
    final onYellow = color == LioraTokens.learnYellow;
    return Stack(children: [
      Positioned.fill(child: ColoredBox(color: color)),
      ..._arrows(step, layout,
          disc: LioraTokens.surface.withValues(alpha: onYellow ? 0.35 : 0.22),
          mark: onYellow ? LioraTokens.ink.withValues(alpha: 0.78) : LioraTokens.surface.withValues(alpha: 0.95)),
      if (glow) _edgeGlow(layout),
    ]);
  }
}

class _ShapeStep extends StatelessWidget {
  const _ShapeStep({required this.step, required this.layout, required this.glow});
  final L0Step step;
  final L0Layout layout;
  final bool glow;
  @override
  Widget build(BuildContext context) {
    final l = layout, d = l.shapeCircle;
    return Stack(children: [
      const _Sky(LioraTokens.bgMeadow),
      _lessonCard(l),
      Positioned.fromRect(
        rect: Rect.fromCenter(center: l.card.center, width: d, height: d),
        child: SizedBox(
          key: const Key('l0-shape-0'),
          child: _Loop(
            period: const Duration(milliseconds: 1800),
            child: _Paint(LessonShapePainter(step.shape ?? 'circle', learnColor(step.color)), size: Size.square(d)),
          ),
        ),
      ),
      ..._arrows(step, l,
          disc: LioraTokens.surface.withValues(alpha: 0.6), mark: LioraTokens.purple500.withValues(alpha: 0.9)),
      if (glow) _edgeGlow(l),
    ]);
  }
}

class _CountStep extends StatelessWidget {
  const _CountStep({required this.c, required this.layout});
  final L0ClassController c;
  final L0Layout layout;
  @override
  Widget build(BuildContext context) {
    final l = layout, s = c.step;
    final spots = l.countSpots(c.spotSeed, s.countTo!);
    final painter = LessonShapePainter(s.shape ?? 'circle', learnColor(s.color));
    return Stack(children: [
      const _Sky(LioraTokens.bgMeadow),
      _lessonCard(l),
      for (var i = 0; i < c.circles; i++)
        Positioned.fromRect(
          rect: spots[i],
          child: SizedBox(
            key: Key('l0-shape-$i'),
            child: _PopIn(child: _Paint(painter, size: spots[i].size)),
          ),
        ),
      if (c.halo && c.circles < spots.length)
        Positioned.fromRect(
          key: const Key('l0-help-halo'),
          rect: spots[c.circles],
          child: _Loop(
            period: const Duration(milliseconds: 1800),
            from: 0.5,
            to: 1,
            fade: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  LioraTokens.sun400.withValues(alpha: 0.45),
                  LioraTokens.sun400.withValues(alpha: 0),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _Celebration extends StatelessWidget {
  const _Celebration({required this.layout, required this.shapes});
  final L0Layout layout;
  final int shapes;
  @override
  Widget build(BuildContext context) {
    final l = layout, w = l.size.width, h = l.size.height;
    final ch = l.tablet ? 240.0 : 210.0, shape = l.tablet ? 120.0 : 84.0, gap = l.tablet ? 26.0 : 14.0;
    final burst = l.tablet ? 760.0 : 620.0;
    final charTop = h * 0.24;
    final rowW = shapes * shape + max(0, shapes - 1) * gap;
    return Stack(children: [
      const _Sky(LioraTokens.bgSunrise),
      Positioned(
        left: (w - burst) / 2,
        top: charTop + ch / 2 - burst / 2,
        child: _Paint(RaysPainter(LioraTokens.surface.withValues(alpha: 0.6)), size: Size.square(burst)),
      ),
      _Ground(rect: Rect.fromLTWH((w - ch * 1.5) / 2, charTop + ch - 30, ch * 1.5, 64)),
      Positioned(left: (w - ch) / 2, top: charTop, child: _Character(pose: CharacterPose.cheer, width: ch)),
      for (var k = 0; k < shapes; k++)
        Positioned(
          left: (w - rowW) / 2 + k * (shape + gap),
          top: charTop + ch + LioraTokens.s5,
          child: _PopIn(
            delay: Duration(milliseconds: 200 * k),
            child: _Paint(const LessonShapePainter('circle', LioraTokens.learnNeutral), size: Size.square(shape)),
          ),
        ),
      _sparkle(w * 0.2, h * 0.14, 26),
      _sparkle(w * 0.75, h * 0.18, 20),
      _sparkle(w * 0.15, h * 0.5, 16),
      _sparkle(w * 0.8, h * 0.52, 24),
    ]);
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.layout,
    required this.day,
    required this.stickers,
    required this.placed,
    required this.onToday,
  });
  final L0Layout layout;
  final DateTime day;
  final Set<String> stickers;
  final bool placed;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final l = layout;
    final first = DateTime(day.year, day.month, 1);
    final lead = first.weekday % 7; // Sunday first
    final days = _daysInMonth(day.year, day.month);
    final rows = ((lead + days) / 7).ceil();
    final sheet = l.calendarSheet(rows);
    final todayTile = l.dayRect(sheet, lead + day.day - 1);
    final target = l.todayTarget(todayTile, LioraTokens.tapToddler);
    final charW = l.calendarCharacter;
    final numberStyle = TextStyle(
      color: LioraTokens.inkSoft,
      fontSize: l.dayNumberSize,
      fontWeight: FontWeight.w800,
      decoration: TextDecoration.none,
      height: 1,
    );
    final note = l.tablet ? 56.0 : 48.0;
    return Stack(clipBehavior: Clip.none, children: [
      const _Sky(LioraTokens.bgDream),
      // The closing music, shown as a soft note.
      Positioned(
        left: (l.size.width - note) / 2,
        top: l.tablet ? 22 : 62,
        child: Container(
          width: note,
          height: note,
          padding: EdgeInsets.all(note * 0.22),
          decoration: const BoxDecoration(
            color: LioraTokens.surface,
            shape: BoxShape.circle,
            boxShadow: LioraTokens.shadowCard,
          ),
          child: const _Paint(NotePainter(LioraTokens.purple500), size: Size.infinite),
        ),
      ),
      Positioned.fromRect(
        rect: sheet,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: LioraTokens.surface,
            borderRadius: BorderRadius.all(Radius.circular(LioraTokens.radiusSheet)),
            boxShadow: LioraTokens.shadowFloat,
          ),
        ),
      ),
      for (var d = 1; d <= days; d++) ..._dayTile(l, sheet, lead + d - 1, d, numberStyle),
      // The animal sits on the sheet's top edge, over the empty first cells.
      Positioned(
        left: sheet.left + (l.tablet ? 44 : 8),
        top: sheet.top - charW + l.sheetPad,
        child: _Character(pose: placed ? CharacterPose.cheer : CharacterPose.idle, width: charW),
      ),
      if (!placed)
        Positioned.fromRect(
          rect: target,
          child: Semantics(
            button: true,
            child: GestureDetector(
              key: const Key('l0-today'),
              behavior: HitTestBehavior.opaque,
              onTap: onToday,
              child: const SizedBox.expand(),
            ),
          ),
        ),
    ]);
  }

  List<Widget> _dayTile(L0Layout l, Rect sheet, int cell, int d, TextStyle numberStyle) {
    final r = l.dayRect(sheet, cell);
    final isToday = d == day.day;
    final key = dayKey(DateTime(day.year, day.month, d));
    final hasSticker = stickers.contains(key) && !isToday;
    final color = isToday
        ? LioraTokens.sun400
        : d > day.day
            ? LioraTokens.surfaceTintSoft
            : LioraTokens.surfaceTint;
    return [
      Positioned.fromRect(
        rect: r,
        child: isToday && !placed
            ? _Loop(
                period: const Duration(milliseconds: 1800),
                from: 1,
                to: 1.06,
                child: _tile(color, isToday, glow: true),
              )
            : _tile(color, isToday),
      ),
      Positioned(
        left: r.left + l.dayGap,
        top: r.top + l.dayGap * 0.6,
        child: Text('$d', style: numberStyle),
      ),
      if (hasSticker || (isToday && placed))
        Positioned.fromRect(
          rect: Rect.fromCenter(center: r.center.translate(0, r.height * 0.08), width: r.width * 0.7, height: r.height * 0.7),
          child: isToday
              ? const KeyedSubtree(key: Key('l0-sticker'), child: _PopIn(child: _Paint(StickerPainter(), size: Size.infinite)))
              : const _Paint(StickerPainter(), size: Size.infinite),
        ),
    ];
  }

  Widget _tile(Color color, bool isToday, {bool glow = false}) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(LioraTokens.radiusTile)),
          boxShadow: [
            if (isToday) LioraTokens.lipSun,
            if (glow) BoxShadow(color: LioraTokens.sun400.withValues(alpha: 0.6), blurRadius: LioraTokens.s3),
          ],
        ),
      );
}

int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;
