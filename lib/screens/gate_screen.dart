// Screen 9 · Gate, step 2 (preview v6 "gate"; ADR-003 §3, LIO-62 §4): type
// the number written in words. A wrong answer gives a new number. No
// lockout, no counter, no timer, nothing saved. The house goes back to play.
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../a11y/a11y.dart';
import '../art/icons.dart';
import '../gate/gate.dart';
import '../profiles/age.dart';
import '../theme/fonts.dart';
import '../theme/metrics.dart';
import '../theme/tokens.dart';
import 'child_screens.dart';
import 'strings.dart';
import 'ui_kit.dart';

class GateScreen extends StatefulWidget {
  const GateScreen({
    super.key,
    required this.words,
    required this.random,
    required this.strings,
    required this.band,
    required this.onOpened,
    required this.onHouse,
  });

  final GateWords words;
  final Random random;

  /// The parent-area language.
  final Strings strings;

  /// The band of the child who may have landed here (the house size).
  final AgeBand band;
  final VoidCallback onOpened;
  final VoidCallback onHouse;

  @override
  State<GateScreen> createState() => _GateScreenState();
}

class _GateScreenState extends State<GateScreen> {
  late final GateChallenge _gate = GateChallenge(widget.words, widget.random);
  bool _wrong = false;
  bool _opened = false;

  void _digit(int d) {
    if (_opened) return;
    final r = _gate.type(d);
    setState(() {
      if (r == GateOutcome.newNumber) _wrong = true;
    });
    if (r == GateOutcome.opened) {
      _opened = true;
      widget.onOpened();
    }
  }

  void _delete() => setState(_gate.delete);

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final size = MediaQuery.sizeOf(context);
    final tablet = isTabletSize(size);
    final sp = roundButtonSize(widget.band);
    final origin = roundButtonOrigin(tablet);
    final entered = _gate.entered;
    final (kw, kh) = Metrics.gateKey;
    final (sw, sh) = Metrics.gateSlot;

    Widget key(String id, String label, VoidCallback onTap, Widget face) => Tappable(
          key: Key('gate-key-$id'),
          label: label,
          onTap: onTap,
          child: SizedBox(
            width: kw,
            height: kh,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: LioraTokens.surface,
                borderRadius: BorderRadius.circular(LioraTokens.radiusTile),
                boxShadow: LioraTokens.shadowCard,
              ),
              child: Center(child: face),
            ),
          ),
        );

    Widget digitKey(int d) => key('$d', '$d', () => _digit(d),
        Text('$d', style: LioraFonts.displayStyle(size: 28)));

    final keypad = Column(children: [
      for (final row in const [
        [1, 2, 3],
        [4, 5, 6],
        [7, 8, 9],
      ]) ...[
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, d) in row.indexed) ...[
            if (i > 0) const SizedBox(width: Metrics.gateKeyGap),
            digitKey(d),
          ],
        ]),
        const SizedBox(height: Metrics.gateKeyGap),
      ],
      Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: kw, height: kh),
        const SizedBox(width: Metrics.gateKeyGap),
        digitKey(0),
        const SizedBox(width: Metrics.gateKeyGap),
        key('delete', s.t('gate.del'), _delete, const LioraIcon(LioraIconName.del, color: LioraTokens.inkSoft, size: 30)),
      ]),
    ]);

    final slots = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < _gate.slots; i++) ...[
        if (i > 0) const SizedBox(width: 12),
        SizedBox(
          key: Key('gate-slot-$i'),
          width: sw,
          height: sh,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: LioraTokens.surfaceTint,
              borderRadius: BorderRadius.circular(LioraTokens.radiusTile),
              border: i == entered.length
                  ? Border.all(color: LioraTokens.purple500, width: LioraTokens.brush)
                  : null,
            ),
            child: Center(
              child: Text(i < entered.length ? entered[i] : '', style: LioraFonts.displayStyle(size: 30)),
            ),
          ),
        ),
      ],
    ]);

    final cardTop = tablet ? 120.0 : sp + 110;
    final card = SizedBox(
      width: tablet ? Metrics.gateCardTablet : Metrics.gateCardPhone,
      child: CardBox(
        float: true,
        sheet: true,
        padding: tablet ? const EdgeInsets.symmetric(vertical: 28, horizontal: 30) : const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
        child: Column(children: [
          PillTag(text: s.t('gate.tag')),
          const SizedBox(height: 14),
          Text(s.t(_wrong ? 'gate.wrong' : 'gate.prompt'), style: Txt.h2(), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(_gate.words,
              style: LioraFonts.displayStyle(size: tablet ? 38 : 34, color: LioraTokens.purple500),
              textAlign: TextAlign.center),
          const SizedBox(height: 14),
          slots,
          const SizedBox(height: 22),
          keypad,
        ]),
      ),
    );

    return Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: LioraTokens.surfaceCalm),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: tablet ? 220 : 260,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LioraTokens.bgDream,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(LioraTokens.radiusSheet)),
          ),
        ),
      ),
      SingleChildScrollView(
        clipBehavior: Clip.none,
        padding: EdgeInsets.only(top: cardTop, bottom: 32),
        child: Center(child: card),
      ),
      Positioned(
        left: origin.dx,
        top: origin.dy,
        child: RoundButton(
          key: const Key('gate-house'),
          size: sp,
          icon: LioraIconName.home,
          label: s.t('gate.back'),
          onTap: widget.onHouse,
        ),
      ),
    ]);
  }
}
