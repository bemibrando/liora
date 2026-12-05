// Building blocks of the v6 screens, from the board-approved preview's CSS
// (LIO-17 v6, LIO-77 v8): pills, chips, cards, the ⚙ and round child
// buttons. Colours, radii, shadows and type sizes are LioraTokens only.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../a11y/a11y.dart';
import '../art/icons.dart';
import '../theme/fonts.dart';
import '../theme/metrics.dart';
import '../theme/tokens.dart';

bool isTabletSize(Size s) => s.width >= Metrics.tabletMinWidth;

/// Text styles of the preview (`h1`, `h2`, `.lead`, `.small`, `.field>label`).
abstract final class Txt {
  static TextStyle h1([double size = LioraTokens.fsTitle]) =>
      LioraFonts.displayStyle(size: size).copyWith(height: 1.15);
  static TextStyle h2() => LioraFonts.displayStyle(size: 22);
  static TextStyle lead() => LioraFonts.bodyStyle(size: LioraTokens.fsBody, color: LioraTokens.inkSoft, height: 1.45);
  static TextStyle body([Color? color]) => LioraFonts.bodyStyle(size: LioraTokens.fsBody, color: color);
  static TextStyle small() => LioraFonts.bodyStyle(size: LioraTokens.fsSmall, color: LioraTokens.inkSoft, height: 1.45);
  static TextStyle label() => LioraFonts.bodyStyle(size: Metrics.labelFont, weight: FontWeight.w800);
  static TextStyle tag() => LioraFonts.bodyStyle(size: 13, weight: FontWeight.w800, color: LioraTokens.purple700);
}

/// A text with `{name}` filled in. When the phone's font must draw the name
/// (a character missing from the bundled JA subset), the whole name is one
/// span in the system font and never mixed (ADR-003 §5, v7 addendum).
class NameText extends StatelessWidget {
  const NameText(this.template, {super.key, required this.name, this.values = const {}, this.style, this.textAlign});

  final String template;
  final String name;
  final Map<String, Object> values;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    var t = template;
    values.forEach((k, v) => t = t.replaceAll('{$k}', '$v'));
    final parts = t.split('{name}');
    final nameStyle = nameNeedsSystemFont(name) ? LioraFonts.systemNameStyle : null;
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (parts[i].isNotEmpty) TextSpan(text: parts[i]),
          if (i < parts.length - 1) TextSpan(text: name, style: nameStyle),
        ],
      ]),
      style: style,
      textAlign: textAlign,
    );
  }
}

enum PillKind { purple, soft, mint, danger, off }

/// `.btn`: a pill with a lip. 60 tall, or 48 with [small].
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.onTap,
    this.text,
    this.kind = PillKind.purple,
    this.small = false,
    this.wide = false,
    this.icon,
    this.trailingIcon,
    this.textColor,
    this.minWidth = 0,
    this.spaceBetween = false,
  });

  final String label;
  final Widget? text;
  final VoidCallback? onTap;
  final PillKind kind;
  final bool small;
  final bool wide;
  final LioraIconName? icon;
  final LioraIconName? trailingIcon;
  final Color? textColor;
  final double minWidth;
  final bool spaceBetween;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && kind != PillKind.off;
    final k = enabled ? kind : PillKind.off;
    final (bg, fg, lip) = switch (k) {
      PillKind.purple => (LioraTokens.purple500, LioraTokens.onBrand, LioraTokens.lipPurple),
      PillKind.mint => (LioraTokens.mint500, LioraTokens.ink, LioraTokens.lipMint),
      PillKind.soft => (
          LioraTokens.surface,
          LioraTokens.purple500,
          [BoxShadow(color: LioraTokens.purple100, offset: const Offset(0, 6))]
        ),
      PillKind.danger => (LioraTokens.danger600, LioraTokens.onBrand, LioraTokens.lipDanger),
      PillKind.off => (LioraTokens.surfaceOff, LioraTokens.inkSoft, const <BoxShadow>[]),
    };
    final color = textColor ?? fg;
    final h = small ? Metrics.pillSmallHeight : Metrics.pillHeight;
    final style = LioraFonts.bodyStyle(
        size: small ? Metrics.pillSmallFont : Metrics.pillFont, weight: FontWeight.w800, color: color);
    final content = <Widget>[
      if (icon != null) LioraIcon(icon!, color: color),
      Flexible(child: text ?? Text(label, style: style, textAlign: TextAlign.center)),
      if (trailingIcon != null) LioraIcon(trailingIcon!, color: color),
    ];
    return Tappable(
      label: label,
      onTap: enabled ? onTap : null,
      enabled: enabled,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: h, minWidth: math.max(minWidth, h)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(LioraTokens.radiusPill),
            boxShadow: k == PillKind.off ? null : [...lip, ...LioraTokens.shadowCard],
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: small ? Metrics.pillSmallPadding : Metrics.pillPadding, vertical: 6),
            child: DefaultTextStyle.merge(
              style: style,
              child: Row(
                mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: spaceBetween ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < content.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    content[i],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.chip`: 48 tall; `on` is purple with a lip.
class ChipButton extends StatelessWidget {
  const ChipButton({super.key, required this.label, required this.on, required this.onTap, this.leading, this.trailing, this.text});

  final String label;
  final bool on;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;
  final Widget? text;

  @override
  Widget build(BuildContext context) {
    final fg = on ? LioraTokens.onBrand : LioraTokens.ink;
    return Tappable(
      label: label,
      selected: on,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Metrics.pillSmallHeight, minWidth: Metrics.pillSmallHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: on ? LioraTokens.purple500 : LioraTokens.surface,
            borderRadius: BorderRadius.circular(LioraTokens.radiusPill),
            boxShadow: on ? [...LioraTokens.lipPurple, ...LioraTokens.shadowCard] : LioraTokens.shadowCard,
          ),
          child: Padding(
            padding: EdgeInsets.only(left: leading == null ? 18 : 8, right: 18),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (leading != null) ...[leading!, const SizedBox(width: 8)],
              Flexible(
                child: DefaultTextStyle.merge(
                  style: LioraFonts.bodyStyle(size: Metrics.chipFont, weight: FontWeight.w700, color: fg),
                  child: text ?? Text(label),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            ]),
          ),
        ),
      ),
    );
  }
}

/// `.card` (with `.float` and `.sheet`).
class CardBox extends StatelessWidget {
  const CardBox({super.key, required this.child, this.float = false, this.sheet = false, this.padding});
  final Widget child;
  final bool float;
  final bool sheet;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: LioraTokens.surface,
          borderRadius: BorderRadius.circular(sheet ? LioraTokens.radiusSheet : LioraTokens.radiusCard),
          boxShadow: float ? LioraTokens.shadowFloat : LioraTokens.shadowCard,
        ),
        child: Padding(padding: padding ?? const EdgeInsets.symmetric(vertical: LioraTokens.s2, horizontal: 20), child: child),
      );
}

/// `.tint`: a soft purple box.
class TintBox extends StatelessWidget {
  const TintBox({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: LioraTokens.surfaceTint,
          borderRadius: BorderRadius.circular(LioraTokens.radiusTile),
        ),
        child: Padding(padding: padding ?? const EdgeInsets.symmetric(vertical: 12, horizontal: 16), child: child),
      );
}

/// `.pill-tag`.
class PillTag extends StatelessWidget {
  const PillTag({super.key, required this.text, this.icon, this.mint = false});
  final String text;
  final LioraIconName? icon;
  final bool mint;

  @override
  Widget build(BuildContext context) {
    final fg = mint ? LioraTokens.ink : LioraTokens.purple700;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: mint ? LioraTokens.mint500 : LioraTokens.purple100,
        borderRadius: BorderRadius.circular(LioraTokens.radiusPill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[LioraIcon(icon!, color: fg, size: 20), const SizedBox(width: 6)],
          Flexible(child: Text(text, style: Txt.tag().copyWith(color: fg))),
        ]),
      ),
    );
  }
}

/// `.field`: a bold label over its control.
class Field extends StatelessWidget {
  const Field({super.key, required this.label, required this.child, this.labelWidget});
  final String label;
  final Widget? labelWidget;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: LioraTokens.s2),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          DefaultTextStyle.merge(style: Txt.label(), child: labelWidget ?? Text(label)),
          const SizedBox(height: LioraTokens.s1),
          child,
        ]),
      );
}

/// `.inp` with a caret: a tap opens a list.
class SelectBox extends StatelessWidget {
  const SelectBox({super.key, required this.label, required this.value, required this.placeholder, required this.onTap});
  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tappable(
        label: value == null ? label : '$label: $value',
        onTap: onTap,
        child: InputBox(
          child: Row(children: [
            Expanded(
              child: Text(value ?? placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LioraFonts.bodyStyle(
                      size: Metrics.inputFont, color: value == null ? LioraTokens.inkSoft : LioraTokens.ink)),
            ),
            if (onTap != null) const LioraIcon(LioraIconName.caret, color: LioraTokens.inkSoft, size: 20),
          ]),
        ),
      );
}

/// The `.inp` box.
class InputBox extends StatelessWidget {
  const InputBox({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Metrics.inputHeight, minWidth: Metrics.pillSmallHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: LioraTokens.surfaceTint,
            borderRadius: BorderRadius.circular(LioraTokens.radiusTile),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Align(alignment: AlignmentDirectional.centerStart, widthFactor: 1, child: child),
          ),
        ),
      );
}

/// A one-line text input in the `.inp` box. One semantics node, the size of
/// the box.
class TextInput extends StatefulWidget {
  const TextInput({super.key, required this.label, required this.initial, required this.placeholder, required this.onChanged});
  final String label;
  final String initial;
  final String placeholder;
  final ValueChanged<String> onChanged;

  @override
  State<TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<TextInput> {
  late final _controller = TextEditingController(text: widget.initial);
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = LioraFonts.bodyStyle(size: Metrics.inputFont);
    return MergeSemantics(
      child: Semantics(
        textField: true,
        label: widget.label,
        onTap: _focus.requestFocus,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _focus.requestFocus,
          child: InputBox(
            child: Stack(alignment: AlignmentDirectional.centerStart, children: [
              ValueListenableBuilder(
                valueListenable: _controller,
                builder: (context, v, _) => v.text.isEmpty
                    ? ExcludeSemantics(
                        child: Text(widget.placeholder, style: style.copyWith(color: LioraTokens.inkSoft)))
                    : const SizedBox.shrink(),
              ),
              EditableText(
                controller: _controller,
                focusNode: _focus,
                style: style,
                cursorColor: LioraTokens.purple500,
                backgroundCursorColor: LioraTokens.inkSoft,
                maxLines: 1,
                onChanged: widget.onChanged,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The 40 × 40 ⚙ on every child screen (screen 9, step 1). Only a hold of
/// [Metrics.holdToOpen] opens; a tap or an early lift does nothing and the
/// ring goes back. No sound. The ring fills even with reduce motion.
class HoldToOpen extends StatefulWidget {
  const HoldToOpen({super.key, required this.label, required this.onOpened});
  final String label;
  final VoidCallback onOpened;

  @override
  State<HoldToOpen> createState() => _HoldToOpenState();
}

class _HoldToOpenState extends State<HoldToOpen> with SingleTickerProviderStateMixin {
  late final _ring = AnimationController(vsync: this, duration: Metrics.holdToOpen);
  Timer? _timer;

  void _down(PointerDownEvent _) {
    _timer?.cancel();
    _ring.forward(from: 0);
    _timer = Timer(Metrics.holdToOpen, () {
      _timer = null;
      _ring.value = 0;
      widget.onOpened();
    });
  }

  void _up([PointerEvent? _]) {
    if (_timer == null) return;
    _timer!.cancel();
    _timer = null;
    _ring.reverse();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: widget.label,
        onLongPress: widget.onOpened,
        child: ExcludeSemantics(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _down,
            onPointerUp: _up,
            onPointerCancel: _up,
            child: SizedBox.square(
              dimension: Metrics.parentIcon,
              child: CustomPaint(
                foregroundPainter: _RingPainter(_ring),
                child: const DecoratedBox(
                  decoration: BoxDecoration(color: LioraTokens.parentIconBg, shape: BoxShape.circle),
                  child: Center(child: LioraIcon(LioraIconName.gear, color: LioraTokens.inkSoft)),
                ),
              ),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value <= 0) return;
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 + 4);
    canvas.drawArc(
      r,
      -math.pi / 2,
      2 * math.pi * t.value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = LioraTokens.brush
        ..strokeCap = StrokeCap.round
        ..color = LioraTokens.purple500,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}

/// `.round-btn`: the speaker or the house, max(72, band) wide.
class RoundButton extends StatelessWidget {
  const RoundButton({super.key, required this.size, required this.icon, required this.label, required this.onTap, this.purple = false});
  final double size;
  final LioraIconName icon;
  final String label;
  final VoidCallback? onTap;
  final bool purple;

  @override
  Widget build(BuildContext context) => Tappable(
        label: label,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: purple ? LioraTokens.purple500 : LioraTokens.surface,
              boxShadow: purple ? [...LioraTokens.lipPurple, ...LioraTokens.shadowCard] : LioraTokens.shadowCard,
            ),
            child: Center(
              child: LioraIcon(icon, color: purple ? LioraTokens.onBrand : LioraTokens.purple500, size: size * 0.46),
            ),
          ),
        ),
      );
}

/// A gentle repeating scale (`.breathe` 1.02 over 3 s, `.pulse` 1.05 over
/// 1.6 s). Still with the phone's reduce-motion setting.
class Breathe extends StatefulWidget {
  const Breathe({super.key, required this.child, this.scale = 1.02, this.period = const Duration(seconds: 3), this.alignment = Alignment.bottomCenter, this.enabled = true});
  final Widget child;
  final double scale;
  final Duration period;
  final Alignment alignment;
  final bool enabled;

  @override
  State<Breathe> createState() => _BreatheState();
}

class _BreatheState extends State<Breathe> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.period);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.enabled && !reduceMotion(context);
    if (!on) {
      if (_c.isAnimating) _c.stop();
      return widget.child;
    }
    if (!_c.isAnimating) _c.repeat();
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final s = 1 + (widget.scale - 1) * (0.5 - 0.5 * math.cos(2 * math.pi * _c.value));
        return Transform.scale(scale: s, alignment: widget.alignment, child: child);
      },
      child: widget.child,
    );
  }
}


/// A grown-up setup page (`setupPage`): a dream band at the top, one big
/// white card, and the lion peeking over the card's top edge. The page
/// scrolls; its content is not clipped so the semantics tree always holds
/// whole controls.
class SetupPage extends StatelessWidget {
  const SetupPage({
    super.key,
    required this.band,
    required this.cardTop,
    required this.maxWidth,
    required this.inner,
    required this.cardPadding,
    this.hero,
    this.heroWidth = 150,
    this.heroLeft,
    this.heroBreathes = true,
    this.above,
  });

  final double band;
  final double cardTop;
  final double maxWidth;
  final Widget inner;
  final EdgeInsets cardPadding;
  final Widget? hero;
  final double heroWidth;
  final double? heroLeft;
  final bool heroBreathes;
  final Widget? above;

  @override
  Widget build(BuildContext context) {
    final heroHeight = heroWidth * 230 / 200;
    return ColoredBox(
      color: LioraTokens.surfaceCalm,
      child: SingleChildScrollView(
        clipBehavior: Clip.none,
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: band,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LioraTokens.bgDream,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(LioraTokens.radiusSheet)),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(28, above == null ? cardTop : 24, 28, 40),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (above != null) ...[
                    Align(alignment: AlignmentDirectional.centerStart, child: above!),
                    SizedBox(height: math.max(0, cardTop - 24 - Metrics.pillSmallHeight - 6)),
                  ],
                  Stack(clipBehavior: Clip.none, children: [
                    CardBox(float: true, sheet: true, padding: cardPadding, child: inner),
                    if (hero != null)
                      Positioned(
                        top: -heroHeight * 0.78,
                        left: heroLeft,
                        right: heroLeft == null ? 22 : null,
                        width: heroWidth,
                        height: heroHeight,
                        child: IgnorePointer(child: Breathe(enabled: heroBreathes, child: hero!)),
                      ),
                  ]),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
