import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import 'ja_subset.g.dart';
import 'tokens.dart';

/// Families bundled in the app (pubspec `fonts:`), named as in tokens.css.
abstract final class LioraFonts {
  static const baloo = 'Baloo 2';
  static const nunito = 'Nunito';
  static const mPlusRounded = 'M PLUS Rounded 1c';
  static const bundled = {baloo, nunito, mPlusRounded};

  /// `--font-display` and `--font-body` without the platform names the
  /// engine cannot load by name (the phone's own font is the last fallback).
  static final display = [for (final f in LioraTokens.fontDisplay) if (bundled.contains(f)) f];
  static final body = [for (final f in LioraTokens.fontBody) if (bundled.contains(f)) f];

  /// A style in the display stack (Baloo 2, then M PLUS Rounded 1c, then Nunito).
  static TextStyle displayStyle({required double size, FontWeight weight = FontWeight.w800, Color? color}) =>
      TextStyle(
        fontFamily: display.first,
        fontFamilyFallback: display.skip(1).toList(),
        fontSize: size,
        fontWeight: weight,
        fontVariations: [FontVariation.weight(weight.value.toDouble())],
        color: color ?? LioraTokens.ink,
      );

  /// A style in the body stack (Nunito, then M PLUS Rounded 1c).
  static TextStyle bodyStyle({required double size, FontWeight weight = FontWeight.w600, Color? color, double? height}) =>
      TextStyle(
        fontFamily: body.first,
        fontFamilyFallback: body.skip(1).toList(),
        fontSize: size,
        fontWeight: weight,
        fontVariations: [FontVariation.weight(weight.value.toDouble())],
        color: color ?? LioraTokens.ink,
        height: height,
      );

  /// A nickname the JA subset can't draw in full is drawn wholly in the
  /// phone's own font, never mixed (v7 addendum). Its family is none of the
  /// bundled ones, so the platform default font draws the whole name.
  static const systemNameStyle = TextStyle(fontFamily: 'sans-serif', fontFamilyFallback: <String>[]);

  /// Registers the OFL notices of the bundled fonts (Kai, LIO-73, condition 5).
  static void registerLicences() {
    LicenseRegistry.addLicense(() async* {
      for (final (families, file) in [
        (['Baloo 2'], 'assets/fonts/OFL-Baloo2.txt'),
        (['Nunito'], 'assets/fonts/OFL-Nunito.txt'),
        (['M PLUS Rounded 1c'], 'assets/fonts/OFL-MPLUSRounded1c.txt'),
      ]) {
        yield LicenseEntryWithLineBreaks(families, await rootBundle.loadString(file));
      }
    });
  }
}

/// True if any character of [name] is missing from the bundled fonts: the
/// JA subset, or the Latin letters of Nunito and Baloo 2 (accented names
/// such as "Zé" stay in the Liora fonts).
bool nameNeedsSystemFont(String name) => name.runes.any((r) => !_bundledCovers(r));

bool _bundledCovers(int r) =>
    jaSubsetCodePoints.contains(r) || r < 0x0250 || (r >= 0x1E00 && r <= 0x1EFF);
