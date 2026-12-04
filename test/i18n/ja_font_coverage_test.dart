import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../support/cmap.dart';

/// The bundled JA font is a subset (ADR-003 rev 2 §5; Kai's condition 6 on
/// LIO-73): CI fails if any character of the `ja` content is missing from
/// it. Three weights of M PLUS Rounded 1c, as in google/fonts.
const jaFonts = [
  'assets/fonts/MPLUSRounded1c-Regular.ttf',
  'assets/fonts/MPLUSRounded1c-Bold.ttf',
  'assets/fonts/MPLUSRounded1c-ExtraBold.ttf',
];

/// Every character of every string value in assets/i18n/ja/*.json.
Set<int> jaContentCodePoints() {
  final out = <int>{};
  void walk(Object? v) {
    if (v is String) {
      for (final r in v.runes) {
        if (r >= 0x20) out.add(r);
      }
    } else if (v is Map) {
      v.values.forEach(walk);
    } else if (v is List) {
      v.forEach(walk);
    }
  }

  for (final f in Directory('assets/i18n/ja').listSync(recursive: true).whereType<File>()) {
    if (f.path.endsWith('.json')) walk(jsonDecode(f.readAsStringSync()));
  }
  return out;
}

String show(Iterable<int> cps) =>
    cps.map((c) => '${String.fromCharCode(c)} U+${c.toRadixString(16).toUpperCase()}').join(', ');

// ---- synthetic fonts for the reader's own checks -------------------------
Uint8List fontWith(List<int> cmapSubtable, {int platform = 3, int encoding = 1}) {
  final cmap = BytesBuilder()
    ..add(_u16(0))
    ..add(_u16(1))
    ..add(_u16(platform))
    ..add(_u16(encoding))
    ..add(_u32(12))
    ..add(cmapSubtable);
  final table = cmap.toBytes();
  return (BytesBuilder()
        ..add(_u32(0x00010000))
        ..add(_u16(1))
        ..add(_u16(16))
        ..add(_u16(0))
        ..add(_u16(0))
        ..add(ascii.encode('cmap'))
        ..add(_u32(0))
        ..add(_u32(12 + 16))
        ..add(_u32(table.length))
        ..add(table))
      .toBytes();
}

/// Format 4 mapping [first]..[last] to glyphs 1.., plus the final 0xFFFF segment.
List<int> format4(int first, int last) {
  const seg = 2;
  final b = BytesBuilder()
    ..add(_u16(4))
    ..add(_u16(16 + 8 * seg))
    ..add(_u16(0))
    ..add(_u16(seg * 2))
    ..add(_u16(2))
    ..add(_u16(0))
    ..add(_u16(2))
    ..add(_u16(last))
    ..add(_u16(0xFFFF))
    ..add(_u16(0))
    ..add(_u16(first))
    ..add(_u16(0xFFFF))
    ..add(_i16(1 - first))
    ..add(_i16(1))
    ..add(_u16(0))
    ..add(_u16(0));
  return b.toBytes();
}

List<int> format12(int first, int last) => (BytesBuilder()
      ..add(_u16(12))
      ..add(_u16(0))
      ..add(_u32(16 + 12))
      ..add(_u32(0))
      ..add(_u32(1))
      ..add(_u32(first))
      ..add(_u32(last))
      ..add(_u32(5)))
    .toBytes();

List<int> _u16(int v) => (ByteData(2)..setUint16(0, v)).buffer.asUint8List();
List<int> _i16(int v) => (ByteData(2)..setInt16(0, v)).buffer.asUint8List();
List<int> _u32(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();

void main() {
  group('the cmap reader (positive and negative controls)', () {
    test('format 4: finds exactly the mapped characters', () {
      final cps = cmapCodePoints(fontWith(format4(0x41, 0x43)));
      expect(cps, {0x41, 0x42, 0x43});
      expect(cps.contains(0x44), isFalse);
    });

    test('format 12 (3,10): finds characters outside the BMP too', () {
      final cps = cmapCodePoints(fontWith(format12(0x5B57, 0x5B59), encoding: 10));
      expect(cps, {0x5B57, 0x5B58, 0x5B59});
    });

    test('a font without a cmap table is an error, not "everything covered"', () {
      final bytes = fontWith(format4(0x41, 0x41));
      bytes.setRange(12, 16, ascii.encode('xxxx'));
      expect(() => cmapCodePoints(bytes), throwsA(isA<CmapError>()));
    });
  });

  group('JA subset font covers every ja character', () {
    final content = jaContentCodePoints();

    test('the ja content is not empty (the check really looks at something)', () {
      expect(content.length, greaterThan(50));
      expect(content.any((c) => c >= 0x3040 && c <= 0x30FF), isTrue, reason: 'kana present');
      expect(content.any((c) => c >= 0x4E00 && c <= 0x9FFF), isTrue, reason: 'kanji present');
    });

    for (final path in jaFonts) {
      test('$path has every ja character, all printable ASCII, and is a subset', () {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'missing $path');
        final cps = cmapCodePoints(file.readAsBytesSync());
        final missing = content.difference(cps).toList()..sort();
        expect(missing, isEmpty, reason: 'missing from $path: ${show(missing)}');
        final ascii = {for (var c = 0x20; c <= 0x7E; c++) c};
        final missingAscii = ascii.difference(cps).toList()..sort();
        expect(missingAscii, isEmpty, reason: 'ASCII missing from $path: ${show(missingAscii)}');
        expect(cps.length, lessThan(2000),
            reason: 'the full font has 8,546 glyphs; this must be the subset (APK under 10 MB)');
      });
    }
  });
}
