import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Liora design tokens v2, copied from `liora-visual-style/tokens.css`
/// (3 Dec 2026). Screens use these names only; never hard-code a colour,
/// size or timing. If a value is missing, add it to tokens.css first (Mei),
/// then here.
abstract final class LioraTokens {
  // Backgrounds: soft pastel gradients (160deg in CSS).
  static const bgDream = [Color(0xFFEBDDFF), Color(0xFFD9E4FF), Color(0xFFC4ECFF)];
  static const bgSunrise = [Color(0xFFFFF1C9), Color(0xFFFFE0EC)];
  static const bgMeadow = [Color(0xFFD8F8EC), Color(0xFFC9EEFF)];
  static const surface = Color(0xFFFFFFFF);
  static const surfaceTint = Color(0xFFF6F0FF);
  static const surfaceTintSoft = Color(0xFFF9F6FF);

  // Brand
  static const purple500 = Color(0xFF7B4DFF);
  static const purple700 = Color(0xFF5A2FD6);
  static const purple100 = Color(0xFFEDE5FF);
  static const sun400 = Color(0xFFFFD23F);
  static const sun600 = Color(0xFFF2A900);
  static const mint500 = Color(0xFF2FD3A0);
  static const peach400 = Color(0xFFFF9B85);
  static const pink200 = Color(0xFFFFD6E5);

  // Text
  static const ink = Color(0xFF2E1A5C);
  static const inkSoft = Color(0xFF6B5A93);
  static const onBrand = Color(0xFFFFFFFF);

  // Learning colours: lesson content only, never UI chrome.
  static const learnRed = Color(0xFFE8322E);
  static const learnBlue = Color(0xFF2459E0);
  static const learnYellow = Color(0xFFFFCC00);
  static const learnNeutral = Color(0xFFB9B0A4);

  // Brush: the thinnest mark allowed.
  static const brush = 4.0;
  static const brush2 = 6.0;
  static const brush3 = 8.0;

  // Shape
  static const radiusCard = 28.0;
  static const radiusSheet = 36.0;
  static const radiusTile = 22.0;

  // Elevation (purple-tinted, never grey)
  static const shadowCard = [
    BoxShadow(offset: Offset(0, 14), blurRadius: 32, color: Color(0x295B2FD6)),
  ];
  static const shadowFloat = [
    BoxShadow(offset: Offset(0, 22), blurRadius: 44, color: Color(0x3D5B2FD6)),
  ];
  static const lipSun = BoxShadow(offset: Offset(0, 6), color: sun600);

  // Type
  static const fsLabel = 22.0;

  // Tap targets by age band
  static const tapToddler = 112.0;
  static const tapPreschool = 88.0;
  static const tapEarly = 64.0;

  // Spacing (8 pt grid)
  static const s1 = 8.0, s2 = 16.0, s3 = 24.0, s4 = 32.0, s5 = 48.0, s6 = 64.0;

  // Motion
  static const easeBounce = Cubic(0.34, 1.56, 0.64, 1);
  static const easeSoft = Cubic(0.25, 0.8, 0.25, 1);
  static const durTap = Duration(milliseconds: 120);
  static const durPop = Duration(milliseconds: 420);
  static const durCelebrate = Duration(milliseconds: 1200);

  /// CSS `linear-gradient(160deg, …)`: 160° from "up", clockwise.
  static LinearGradient gradient160(List<Color> colors) => LinearGradient(
        begin: const Alignment(-0.342, -0.940),
        end: const Alignment(0.342, 0.940),
        colors: colors,
      );
}
