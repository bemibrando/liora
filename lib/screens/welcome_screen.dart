// Screen 1 · Welcome and language, with the offline state (preview v6
// "welcome"; ADR-003 §2). Grown-up screen: every target at least 48.
import 'package:flutter/widgets.dart';

import '../art/animals.dart';
import '../art/icons.dart';
import '../theme/fonts.dart';
import '../theme/tokens.dart';
import 'strings.dart';
import 'ui_kit.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.strings, required this.onLanguage});

  /// In the device's language (or the chosen one, once there is one).
  final Strings strings;
  final ValueChanged<String> onLanguage;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final tablet = isTabletSize(MediaQuery.sizeOf(context));
    final title = Text(s.t('welcome.title'),
        style: LioraFonts.displayStyle(size: tablet ? 56 : 44, color: LioraTokens.purple500).copyWith(height: 1));
    final lead = Text.rich(
      TextSpan(children: [
        TextSpan(text: s.t('welcome.sub')),
        const TextSpan(text: '\n'),
        TextSpan(text: s.t('welcome.choose'), style: const TextStyle(color: LioraTokens.ink, fontWeight: FontWeight.w800)),
      ]),
      style: Txt.lead().copyWith(fontSize: tablet ? 19 : null),
      textAlign: tablet ? TextAlign.start : TextAlign.center,
    );
    final buttons = [
      for (final code in v6Languages)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Pill(
            key: Key('welcome-lang-$code'),
            label: s.langName(code),
            kind: PillKind.soft,
            wide: true,
            spaceBetween: true,
            trailingIcon: LioraIconName.speaker,
            textColor: LioraTokens.purple500,
            onTap: () => onLanguage(code),
            text: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(s.langName(code)),
            ),
          ),
        ),
    ];
    final note = Text(s.t('welcome.note'), style: Txt.small());

    if (tablet) {
      return Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: LioraTokens.surfaceCalm),
        const Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 470,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LioraTokens.bgDream,
              borderRadius: BorderRadius.horizontal(right: Radius.circular(LioraTokens.radiusSheet)),
            ),
          ),
        ),
        const Positioned(left: 120, top: 250, width: 230, height: 230 * 230 / 200, child: IgnorePointer(child: Breathe(child: Lion()))),
        Positioned(
          left: 530,
          right: 56,
          top: 0,
          bottom: 0,
          child: SingleChildScrollView(
            clipBehavior: Clip.none,
            padding: const EdgeInsets.only(top: 120, bottom: 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              title,
              const SizedBox(height: 10),
              lead,
              const SizedBox(height: 26),
              ...buttons,
              const SizedBox(height: 8),
              note,
            ]),
          ),
        ),
      ]);
    }
    return SetupPage(
      band: 380,
      cardTop: 290,
      maxWidth: 640,
      hero: const Lion(),
      heroWidth: 170,
      heroLeft: 98,
      cardPadding: const EdgeInsets.symmetric(vertical: 26, horizontal: 22),
      inner: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 92),
        Center(child: title),
        const SizedBox(height: 8),
        lead,
        const SizedBox(height: 20),
        ...buttons,
        note,
      ]),
    );
  }
}

/// The offline state: phase 1 store builds stop here (no account backend).
/// "Try again" asks again; nothing is timed. On a short screen the page
/// scrolls just enough to keep "Try again" in view.
class OfflineScreen extends StatefulWidget {
  const OfflineScreen({super.key, required this.strings, required this.onTryAgain});
  final Strings strings;
  final VoidCallback? onTryAgain;

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  final _action = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _action.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(c, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final onTryAgain = widget.onTryAgain;
    final tablet = isTabletSize(MediaQuery.sizeOf(context));
    return SetupPage(
      band: tablet ? 230 : 300,
      cardTop: tablet ? 230 : 300,
      maxWidth: 640,
      hero: const Lion(sad: true),
      heroWidth: tablet ? 190 : 170,
      heroLeft: tablet ? 225 : 110,
      heroBreathes: false,
      cardPadding: tablet ? const EdgeInsets.symmetric(vertical: 32, horizontal: 36) : const EdgeInsets.symmetric(vertical: 26, horizontal: 22),
      inner: Column(children: [
        const SizedBox(height: 90),
        PillTag(text: s.t('offline.tag')),
        const SizedBox(height: 12),
        Text(s.t('offline.title'), style: Txt.h1(), textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text(s.t('offline.body'), style: Txt.lead(), textAlign: TextAlign.center),
        const SizedBox(height: 18),
        KeyedSubtree(
          key: _action,
          child: Pill(
            key: const Key('welcome-try-again'),
            label: s.t('action.tryAgain'),
            icon: LioraIconName.arrow,
            minWidth: 240,
            onTap: onTryAgain,
          ),
        ),
      ]),
    );
  }
}
