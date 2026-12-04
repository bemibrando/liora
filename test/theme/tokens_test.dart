import 'dart:io';
import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';

/// LIO-65 item 7: the Dart theme values are identical to tokens.css
/// (ADR-003 rev 2 §5; CTO final table #2). The reference is Mei's v2 file
/// attached to LIO-70 (sha256 1dc87f90…ed7096). test/fixtures/tokens_v2_lio70.css
/// has the same text with LF line ends (the attachment uses CRLF), checked
/// on 4 Dec. 69 declarations, no PendingTokens.
///
/// Type mapping is fixed in test/support/contract_v6.md ("theme").
const fixture = 'test/fixtures/tokens_v2_lio70.css';
const appCopy = 'assets/design/tokens.css';

/// One entry per declaration in tokens.css, in file order.
final dartTokens = <String, Object?>{
  '--bg-dream': LioraTokens.bgDream,
  '--bg-sunrise': LioraTokens.bgSunrise,
  '--bg-meadow': LioraTokens.bgMeadow,
  '--bg-night': LioraTokens.bgNight,
  '--surface': LioraTokens.surface,
  '--surface-tint': LioraTokens.surfaceTint,
  '--surface-calm': LioraTokens.surfaceCalm,
  '--surface-tint-soft': LioraTokens.surfaceTintSoft,
  '--surface-off': LioraTokens.surfaceOff,
  '--track-off': LioraTokens.trackOff,
  '--purple-500': LioraTokens.purple500,
  '--purple-700': LioraTokens.purple700,
  '--purple-100': LioraTokens.purple100,
  '--sky-500': LioraTokens.sky500,
  '--sky-700': LioraTokens.sky700,
  '--sun-400': LioraTokens.sun400,
  '--sun-600': LioraTokens.sun600,
  '--mint-500': LioraTokens.mint500,
  '--mint-700': LioraTokens.mint700,
  '--peach-400': LioraTokens.peach400,
  '--pink-200': LioraTokens.pink200,
  '--danger-600': LioraTokens.danger600,
  '--danger-800': LioraTokens.danger800,
  '--ink': LioraTokens.ink,
  '--ink-soft': LioraTokens.inkSoft,
  '--on-brand': LioraTokens.onBrand,
  '--learn-red': LioraTokens.learnRed,
  '--learn-blue': LioraTokens.learnBlue,
  '--learn-yellow': LioraTokens.learnYellow,
  '--learn-neutral': LioraTokens.learnNeutral,
  '--brush': LioraTokens.brush,
  '--brush-2': LioraTokens.brush2,
  '--brush-3': LioraTokens.brush3,
  '--radius-card': LioraTokens.radiusCard,
  '--radius-sheet': LioraTokens.radiusSheet,
  '--radius-pill': LioraTokens.radiusPill,
  '--radius-tile': LioraTokens.radiusTile,
  '--shadow-card': LioraTokens.shadowCard,
  '--shadow-float': LioraTokens.shadowFloat,
  '--lip-purple': LioraTokens.lipPurple,
  '--lip-sun': LioraTokens.lipSun,
  '--lip-mint': LioraTokens.lipMint,
  '--lip-sky': LioraTokens.lipSky,
  '--lip-danger': LioraTokens.lipDanger,
  '--lip-rest': LioraTokens.lipRest,
  '--parent-icon-bg': LioraTokens.parentIconBg,
  '--dim-rest': LioraTokens.dimRest,
  '--scrim-dialog': LioraTokens.scrimDialog,
  '--font-display': LioraTokens.fontDisplay,
  '--font-body': LioraTokens.fontBody,
  '--fs-hero': LioraTokens.fsHero,
  '--fs-title': LioraTokens.fsTitle,
  '--fs-label': LioraTokens.fsLabel,
  '--fs-body': LioraTokens.fsBody,
  '--fs-small': LioraTokens.fsSmall,
  '--tap-toddler': LioraTokens.tapToddler,
  '--tap-preschool': LioraTokens.tapPreschool,
  '--tap-early': LioraTokens.tapEarly,
  '--s1': LioraTokens.s1,
  '--s2': LioraTokens.s2,
  '--s3': LioraTokens.s3,
  '--s4': LioraTokens.s4,
  '--s5': LioraTokens.s5,
  '--s6': LioraTokens.s6,
  '--ease-bounce': LioraTokens.easeBounce,
  '--ease-soft': LioraTokens.easeSoft,
  '--dur-tap': LioraTokens.durTap,
  '--dur-pop': LioraTokens.durPop,
  '--dur-celebrate': LioraTokens.durCelebrate,
};

Map<String, String> parseTokens(String css) {
  final noComments = css.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');
  return {
    for (final m in RegExp(r'(--[a-z0-9-]+)\s*:\s*([^;]+);').allMatches(noComments))
      m.group(1)!: m.group(2)!.trim().replaceAll(RegExp(r'\s+'), ' '),
  };
}

void main() {
  final css = parseTokens(File(fixture).readAsStringSync());

  String resolve(String v) => v.replaceAllMapped(
      RegExp(r'var\((--[a-z0-9-]+)\)'), (m) => resolve(css[m.group(1)]!));

  Color cssColor(String v) {
    v = resolve(v).trim();
    final hex = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(v);
    if (hex != null) return Color(0xFF000000 | int.parse(hex.group(1)!, radix: 16));
    final rgba =
        RegExp(r'^rgba\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*([0-9.]+)\s*\)$').firstMatch(v);
    if (rgba != null) {
      return Color.fromRGBO(int.parse(rgba.group(1)!), int.parse(rgba.group(2)!),
          int.parse(rgba.group(3)!), double.parse(rgba.group(4)!));
    }
    throw FormatException('not a colour: $v');
  }

  void expectColor(Object? actual, Color want, String name) {
    expect(actual, isA<Color>(), reason: name);
    final a = actual! as Color;
    int ch(double x) => (x * 255).round();
    expect(ch(a.r), ch(want.r), reason: '$name red');
    expect(ch(a.g), ch(want.g), reason: '$name green');
    expect(ch(a.b), ch(want.b), reason: '$name blue');
    expect((ch(a.a) - ch(want.a)).abs(), lessThanOrEqualTo(1), reason: '$name alpha');
  }

  double px(String v) {
    final m = RegExp(r'^(-?[0-9.]+)(px)?$').firstMatch(v.trim());
    if (m == null) throw FormatException('not a length: $v');
    return double.parse(m.group(1)!);
  }

  void expectToken(String name, Object? actual) {
    final raw = resolve(css[name]!);
    if (raw.startsWith('linear-gradient(')) {
      expect(actual, isA<LinearGradient>(), reason: name);
      final g = actual! as LinearGradient;
      final body = raw.substring('linear-gradient('.length, raw.length - 1);
      final parts = body.split(RegExp(r',\s*(?![^(]*\))'));
      final angle = double.parse(parts.first.replaceAll('deg', '').trim());
      final stops = [
        for (final p in parts.skip(1))
          () {
            final m = RegExp(r'^(#[0-9A-Fa-f]{6}|rgba\([^)]*\))\s+([0-9.]+)%$').firstMatch(p.trim())!;
            return (cssColor(m.group(1)!), double.parse(m.group(2)!) / 100);
          }(),
      ];
      expect(g.colors, hasLength(stops.length), reason: name);
      for (var i = 0; i < stops.length; i++) {
        expectColor(g.colors[i], stops[i].$1, '$name stop $i');
        expect(g.stops?[i], moreOrLessEquals(stops[i].$2, epsilon: 1e-6), reason: '$name stop $i');
      }
      // CSS: 0deg points up and turns clockwise; screen y grows downwards.
      final rad = angle * pi / 180;
      final want = Offset(sin(rad), -cos(rad));
      final b = g.begin as Alignment, e = g.end as Alignment;
      final dir = Offset(e.x - b.x, e.y - b.y);
      final cosine = (dir.dx * want.dx + dir.dy * want.dy) / dir.distance;
      expect(cosine, greaterThan(0.999), reason: '$name direction ${angle}deg');
      return;
    }
    if (raw.startsWith('cubic-bezier(')) {
      final n = RegExp(r'-?[0-9.]+').allMatches(raw).map((m) => double.parse(m.group(0)!)).toList();
      expect(actual, isA<Cubic>(), reason: name);
      final c = actual! as Cubic;
      expect([c.a, c.b, c.c, c.d], n, reason: name);
      return;
    }
    if (RegExp(r'^[0-9]+ms$').hasMatch(raw)) {
      expect(actual, Duration(milliseconds: int.parse(raw.replaceAll('ms', ''))), reason: name);
      return;
    }
    if (name.startsWith('--font-')) {
      final families = [for (final f in raw.split(',')) f.trim().replaceAll('"', '')];
      expect(actual, families, reason: name);
      return;
    }
    if (name.startsWith('--shadow-') || name.startsWith('--lip-')) {
      final m = RegExp(r'^(-?[0-9.]+(?:px)?) (-?[0-9.]+(?:px)?) (-?[0-9.]+(?:px)?) (.+)$')
          .firstMatch(raw)!;
      expect(actual, isA<List<BoxShadow>>(), reason: name);
      final list = actual! as List<BoxShadow>;
      expect(list, hasLength(1), reason: name);
      final s = list.single;
      expect(s.offset, Offset(px(m.group(1)!), px(m.group(2)!)), reason: '$name offset');
      expect(s.blurRadius, px(m.group(3)!), reason: '$name blur');
      expect(s.spreadRadius, 0, reason: '$name spread');
      expectColor(s.color, cssColor(m.group(4)!), '$name colour');
      return;
    }
    if (raw.startsWith('#') || raw.startsWith('rgba(')) {
      expectColor(actual, cssColor(raw), name);
      return;
    }
    if (raw.endsWith('px')) {
      expect(actual, isA<double>(), reason: name);
      expect(actual, px(raw), reason: name);
      return;
    }
    fail('$name: no mapping for "$raw"');
  }

  test("the app ships Mei's v2 tokens.css unchanged (assets/design/tokens.css)", () {
    expect(File(appCopy).existsSync(), isTrue, reason: 'missing $appCopy');
    // Mei's attachment has CRLF line ends; only those may differ.
    String text(String p) => File(p).readAsStringSync().replaceAll('\r\n', '\n');
    expect(text(appCopy), text(fixture));
  });

  test('69 declarations, one Dart constant each, in file order', () {
    expect(css, hasLength(69));
    expect(dartTokens.keys.toList(), css.keys.toList());
  });

  for (final name in parseTokens(File(fixture).readAsStringSync()).keys) {
    test('$name is identical in Dart', () => expectToken(name, dartTokens[name]));
  }

  test('the tap minimums agree with the fixed numbers the tests use (LIO-41)', () {
    expect(LioraTokens.tapToddler, tapToddler);
    expect(LioraTokens.tapPreschool, tapPreschool);
    expect(LioraTokens.tapEarly, tapEarly);
    for (final b in AgeBand.values) {
      expect(minTap(b), bandMin(b));
    }
  });

  test('lips have no blur (the chunky press look)', () {
    for (final name in css.keys.where((k) => k.startsWith('--lip-'))) {
      expect((dartTokens[name]! as List<BoxShadow>).single.blurRadius, 0, reason: name);
    }
  });
}
