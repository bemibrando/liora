// Child screens: 5 Picker and 6 Home with the 1-hour rest (preview v6
// "picker", "home"; ADR-003 §4, §6). Pictures and voice only: no text for the
// child. Tap sizes follow the band (LIO-41); the ⚙ is the only small target.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../a11y/a11y.dart';
import '../art/animals.dart';
import '../art/icons.dart';
import '../play/play.dart';
import '../profiles/age.dart';
import '../profiles/child_profile.dart';
import '../progress/progress_service.dart';
import '../theme/fonts.dart';
import '../theme/metrics.dart';
import '../theme/tokens.dart';
import 'strings.dart';
import 'ui_kit.dart';

/// The ⚙ in the top-right corner of every child screen (preview
/// `parentIcon`: phone top 58 / right 22, tablet top 20 / right 20).
class ParentIcon extends StatelessWidget {
  const ParentIcon({super.key, required this.label, required this.onOpened});
  final String label;
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context) {
    final tablet = isTabletSize(MediaQuery.sizeOf(context));
    return Positioned(
      top: tablet ? Metrics.parentIconInset : Metrics.parentIconTopPhone,
      right: tablet ? Metrics.parentIconInset : Metrics.parentIconRightPhone,
      child: HoldToOpen(key: const Key('parent-icon'), label: label, onOpened: onOpened),
    );
  }
}

/// Where the speaker and the house sit (top-left).
Offset roundButtonOrigin(bool tablet) => tablet
    ? const Offset(Metrics.roundButtonInset, Metrics.roundButtonInset)
    : const Offset(Metrics.roundButtonLeftPhone, Metrics.roundButtonTopPhone);

double roundButtonSize(AgeBand band) => math.max(Metrics.roundChildButtonFloor, minTap(band));

// ---------------------------------------------------------------------------
// 5 · Picker
// ---------------------------------------------------------------------------

class PickerScreen extends StatelessWidget {
  const PickerScreen({
    super.key,
    required this.children,
    required this.band,
    required this.strings,
    required this.onSpeaker,
    required this.onChild,
    required this.onParent,
  });

  final List<ChildProfile> children;

  /// The youngest live child's band (sharedBand).
  final AgeBand band;

  /// Parent-area language: only for screen-reader labels.
  final Strings strings;
  final VoidCallback onSpeaker;
  final ValueChanged<ChildProfile> onChild;
  final VoidCallback onParent;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final tablet = isTabletSize(size);
    final n = children.length;
    final few = n <= 3;
    final tile = few
        ? (tablet ? Metrics.pickerFewTablet : Metrics.pickerFewPhone)
        : (tablet ? Metrics.pickerManyTablet : math.max(Metrics.pickerManyPhoneFloor, minTap(band)));
    final cols = few ? (tablet ? 3 : 1) : (tablet ? 5 : 2);
    final gap = few
        ? (tablet ? Metrics.pickerFewGapTablet : Metrics.pickerFewGapPhone)
        : (tablet ? Metrics.pickerManyGapTablet : Metrics.pickerManyGapPhone);
    final sp = roundButtonSize(band);
    final origin = roundButtonOrigin(tablet);
    // The tiles start below the speaker with at least the LIO-41 gap.
    final minTop = origin.dy + sp + LioraTokens.s3 + 4;
    final rows = (n / cols).ceil();
    final gridH = rows * tile + (rows - 1) * gap;
    final gridW = math.min(cols, n) * tile + (math.min(cols, n) - 1) * gap;
    final double top;
    if (few) {
      final padTop = math.max(minTop, tablet ? 30.0 : 110.0);
      top = math.max(minTop, padTop + (size.height - padTop - gridH - 40) / 2);
    } else {
      top = math.max(minTop, tablet ? 170.0 : 200.0);
    }

    return Stack(fit: StackFit.expand, children: [
      const DecoratedBox(decoration: BoxDecoration(gradient: LioraTokens.bgDream)),
      SingleChildScrollView(
        padding: EdgeInsets.only(top: top, bottom: 40),
        child: Center(
          child: SizedBox(
            width: gridW,
            child: Wrap(spacing: gap, runSpacing: gap, children: [
              for (final (i, c) in children.indexed)
                Tappable(
                  key: Key('picker-child-${c.id}'),
                  label: strings.animal(c.animal),
                  onTap: () => onChild(c),
                  child: SizedBox.square(
                    dimension: tile,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: LioraTokens.surface,
                        boxShadow: LioraTokens.shadowFloat,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(tile * 0.11),
                        child: Breathe(enabled: few && i == 0, alignment: Alignment.center, child: AnimalHead(c.animal)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
      Positioned(
        left: origin.dx,
        top: origin.dy,
        child: RoundButton(
          key: const Key('picker-speaker'),
          size: sp,
          icon: LioraIconName.speaker,
          label: strings.t('picker.who'),
          purple: true,
          onTap: onSpeaker,
        ),
      ),
      ParentIcon(label: strings.t('gate.parentIcon'), onOpened: onParent),
    ]);
  }
}

// ---------------------------------------------------------------------------
// 6 · Child home and the 1-hour rest
// ---------------------------------------------------------------------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.child,
    required this.play,
    required this.clock,
    required this.parentStrings,
    required this.onReady,
    required this.onStart,
    required this.onRestTap,
    required this.onParent,
  });

  final ChildProfile child;
  final ChildPlay play;
  final Clock clock;

  /// The pill is for grown-ups: in the parent-area language.
  final Strings parentStrings;

  /// Called once the home knows the child can play (to say the invite).
  final VoidCallback onReady;
  final VoidCallback onStart;
  final VoidCallback onRestTap;
  final VoidCallback onParent;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  HomeState? _state;
  Timer? _tick;
  late final _sway = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _sway.dispose();
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    final st = await widget.play.homeState(widget.child.id);
    if (!mounted) return;
    setState(() => _state = st);
    _schedule();
    if (first && st is Ready) widget.onReady();
  }

  /// Wakes up when the shown minute changes or the rest ends: once a minute,
  /// never every second.
  void _schedule() {
    _tick?.cancel();
    final st = _state;
    if (st is! Resting) return;
    final left = st.until.difference(widget.clock.now());
    if (left <= Duration.zero) {
      _tick = Timer(Duration.zero, _load);
      return;
    }
    var next = Duration(microseconds: left.inMicroseconds % Duration.microsecondsPerMinute);
    if (next == Duration.zero) next = const Duration(minutes: 1);
    if (next > left) next = left;
    _tick = Timer(next, _load);
  }

  void _tap() {
    final st = _state;
    if (st == null) return;
    if (st is Resting) {
      _sway.forward(from: 0);
      widget.onRestTap();
    } else {
      widget.onStart();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final tablet = isTabletSize(size);
    final still = reduceMotion(context);
    final st = _state;
    final resting = st is Resting;
    final band = ageBandFor(widget.child.birthday, widget.clock.now().toLocal());
    final label = widget.parentStrings.t('home.start');

    final cw = tablet ? Metrics.characterTablet : Metrics.characterPhone;
    final ch = cw * 230 / 200;
    final ctop = tablet ? 118.0 : 150.0;
    final (hw, hh) = tablet ? Metrics.startCardTablet : Metrics.startCardPhone;
    final htop = tablet ? 384.0 : 402.0;
    final bs = tablet ? Metrics.playButtonTablet : Metrics.playButtonPhone;
    final cx = size.width / 2;

    Widget playButton() {
      final button = SizedBox.square(
        dimension: math.max(bs, minTap(band)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: resting ? LioraTokens.surfaceTint : LioraTokens.mint500,
            boxShadow: resting ? LioraTokens.lipRest : [...LioraTokens.lipMint, ...LioraTokens.shadowCard],
          ),
          child: Center(
            child: LioraIcon(resting ? LioraIconName.moon : LioraIconName.play,
                color: LioraTokens.ink, size: bs * 0.44),
          ),
        ),
      );
      return Tappable(
        key: const Key('home-play'),
        label: label,
        onTap: _tap,
        child: resting
            ? button
            : Breathe(scale: 1.05, period: const Duration(milliseconds: 1600), alignment: Alignment.center, child: button),
      );
    }

    final character = Tappable(
      key: const Key('home-character'),
      label: label,
      onTap: _tap,
      press: false,
      child: SizedBox(
        width: cw,
        height: ch,
        child: AnimalCharacter(widget.child.animal, pose: resting ? Pose.sleep : Pose.wave),
      ),
    );

    return Stack(fit: StackFit.expand, children: [
      const DecoratedBox(decoration: BoxDecoration(gradient: LioraTokens.bgDream)),
      if (resting) const ColoredBox(color: LioraTokens.dimRest),
      // The ground blob under the character.
      Positioned(
        left: cx - (tablet ? 210 : 165),
        top: htop - 46,
        width: tablet ? 420 : 330,
        height: tablet ? 92 : 80,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: LioraTokens.surface.withValues(alpha: 0.65),
            borderRadius: const BorderRadius.all(Radius.elliptical(210, 46)),
          ),
        ),
      ),
      Positioned(
        left: cx - hw / 2,
        top: htop,
        width: hw,
        height: hh,
        child: Tappable(
          key: const Key('home-start-card'),
          label: label,
          onTap: _tap,
          press: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: LioraTokens.surface,
              borderRadius: BorderRadius.circular(LioraTokens.radiusSheet),
              boxShadow: LioraTokens.shadowFloat,
            ),
            child: Padding(
              padding: EdgeInsets.only(top: tablet ? 54 : 48),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
      Positioned(
        left: cx - math.max(bs, minTap(band)) / 2,
        top: htop + (tablet ? 54 : 48) + (hh - (tablet ? 54 : 48) - math.max(bs, minTap(band))) / 2,
        child: playButton(),
      ),
      Positioned(
        left: cx - cw / 2,
        top: ctop,
        width: cw,
        height: ch,
        child: _Sway(
          controller: _sway,
          still: still,
          child: Breathe(enabled: !resting, child: character),
        ),
      ),
      if (st case Resting(:final until))
        Positioned(
          top: tablet ? 22 : 112,
          left: 0,
          right: 0,
          child: Center(
            child: _RestPill(
              key: const Key('home-rest-pill'),
              text: widget.parentStrings.t('home.rest.pill', {'min': minutesLeft(until, widget.clock.now())}),
            ),
          ),
        ),
      ParentIcon(label: widget.parentStrings.t('gate.parentIcon'), onOpened: widget.onParent),
    ]);
  }
}

/// `.sway`: rotate −5° and back, twice. With reduce motion the animal gently
/// fades instead, which is not a movement.
class _Sway extends StatelessWidget {
  const _Sway({required this.controller, required this.still, required this.child});
  final AnimationController controller;
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = controller.value;
          final wave = math.sin(t * 2 * 2 * math.pi).abs();
          if (still) return Opacity(opacity: 1 - 0.3 * wave, child: child);
          return Transform.rotate(
            angle: -5 * math.pi / 180 * wave,
            alignment: Alignment.bottomCenter,
            child: child,
          );
        },
        child: child,
      );
}

/// `.grownline`: "For grown-ups · next class in N min", whole minutes.
class _RestPill extends StatelessWidget {
  const _RestPill({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: LioraTokens.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(LioraTokens.radiusPill),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
          child: Text(text, style: LioraFonts.bodyStyle(size: 13, weight: FontWeight.w800, color: LioraTokens.inkSoft)),
        ),
      );
}
