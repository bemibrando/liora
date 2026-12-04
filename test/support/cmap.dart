// A small pure-Dart reader for the cmap table of a TrueType/OpenType font
// (LIO-73, Kai's condition 6: CI fails if any JA character is missing from
// the subset font). Reads format 12 (full Unicode) or format 4 (BMP).
import 'dart:typed_data';

class CmapError implements Exception {
  CmapError(this.message);
  final String message;
  @override
  String toString() => 'CmapError: $message';
}

/// Every code point the font maps to a real glyph (glyph id != 0).
Set<int> cmapCodePoints(Uint8List bytes) {
  final d = ByteData.sublistView(bytes);
  if (bytes.length < 12) throw CmapError('too short for a font');
  final numTables = d.getUint16(4);
  int? cmapAt;
  for (var i = 0; i < numTables; i++) {
    final r = 12 + 16 * i;
    final tag = String.fromCharCodes(bytes.sublist(r, r + 4));
    if (tag == 'cmap') cmapAt = d.getUint32(r + 8);
  }
  if (cmapAt == null) throw CmapError('no cmap table');

  final n = d.getUint16(cmapAt + 2);
  int? fmt12, fmt4;
  for (var i = 0; i < n; i++) {
    final r = cmapAt + 4 + 8 * i;
    final platform = d.getUint16(r), encoding = d.getUint16(r + 2);
    final sub = cmapAt + d.getUint32(r + 4);
    final format = d.getUint16(sub);
    final unicode = platform == 0 || (platform == 3 && (encoding == 1 || encoding == 10));
    if (!unicode) continue;
    if (format == 12) fmt12 ??= sub;
    if (format == 4) fmt4 ??= sub;
  }
  if (fmt12 != null) return _format12(d, fmt12);
  if (fmt4 != null) return _format4(d, fmt4);
  throw CmapError('no Unicode cmap subtable in format 4 or 12');
}

Set<int> _format12(ByteData d, int at) {
  final groups = d.getUint32(at + 12);
  final out = <int>{};
  for (var g = 0; g < groups; g++) {
    final r = at + 16 + 12 * g;
    final start = d.getUint32(r), end = d.getUint32(r + 4), glyph = d.getUint32(r + 8);
    for (var c = start; c <= end; c++) {
      if (glyph + (c - start) != 0) out.add(c);
    }
  }
  return out;
}

Set<int> _format4(ByteData d, int at) {
  final segX2 = d.getUint16(at + 6);
  final seg = segX2 ~/ 2;
  final ends = at + 14;
  final starts = ends + segX2 + 2;
  final deltas = starts + segX2;
  final rangeOffsets = deltas + segX2;
  final out = <int>{};
  for (var i = 0; i < seg; i++) {
    final end = d.getUint16(ends + 2 * i);
    final start = d.getUint16(starts + 2 * i);
    final delta = d.getInt16(deltas + 2 * i);
    final ro = d.getUint16(rangeOffsets + 2 * i);
    for (var c = start; c <= end && c != 0xFFFF; c++) {
      int glyph;
      if (ro == 0) {
        glyph = (c + delta) & 0xFFFF;
      } else {
        final p = rangeOffsets + 2 * i + ro + 2 * (c - start);
        glyph = d.getUint16(p);
        if (glyph != 0) glyph = (glyph + delta) & 0xFFFF;
      }
      if (glyph != 0) out.add(c);
    }
  }
  return out;
}
