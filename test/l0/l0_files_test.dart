// AC-L0-1 (data file), AC-L0-3 (no open.0x), L0 key completeness in en, pt-BR and ja.
// Reads the repository files only, so it runs before the class is built.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/l0_data.dart';

Object? readJson(String path) {
  final f = File(path);
  expect(f.existsSync(), isTrue, reason: '$path is missing');
  return jsonDecode(f.readAsStringSync());
}

/// Every string anywhere in a JSON value.
Iterable<String> strings(Object? v) sync* {
  if (v is String) yield v;
  if (v is List) {
    for (final x in v) {
      yield* strings(x);
    }
  }
  if (v is Map) {
    for (final e in v.entries) {
      yield e.key.toString();
      yield* strings(e.value);
    }
  }
}

bool hasKanji(String s) => s.runes.any((r) => r >= 0x4E00 && r <= 0x9FFF);

void main() {
  group('lesson data (AC-L0-1)', () {
    test('catalog starts with L0, then L1 and L2', () {
      final c = readJson('assets/lessons/catalog.json') as Map;
      expect((c['lessons'] as List).take(3), ['L0', 'L1', 'L2']);
    });

    test('L0.json: id L0, 2 classes, exactly 9 steps', () {
      final l0 = readJson('assets/lessons/L0.json') as Map;
      expect(l0['id'], 'L0');
      expect(l0['sessions'], 2);
      expect(l0['steps'], isA<List>());
      expect(l0['steps'] as List, hasLength(9));
    });

    test('L0.json names no clip outside the allowlist, and no open.0x (AC-L0-3)', () {
      final all = strings(readJson('assets/lessons/L0.json')).toList();
      expect(all.where((s) => s.startsWith('open.')), isEmpty);
      final clipLike = RegExp(r'^(col|shp|cnt|tot|praise|cal|open|shape|count|color|music|sfx)\.');
      final unknown = all.where((s) => clipLike.hasMatch(s) && !l0Allowlist.contains(s));
      expect(unknown, isEmpty, reason: 'clip keys not allowed in L0: $unknown');
      // Never joined: no key that puts a color and a shape together.
      expect(all.where((s) => RegExp(r'^(shape|count)\.').hasMatch(s)), isEmpty);
    });
  });

  group('L0 voice lines in en, pt-BR and ja', () {
    Map<String, String> lines(String lang) =>
        (readJson('assets/i18n/$lang/l0.json') as Map).map((k, v) => MapEntry('$k', '$v'));

    for (final lang in l0Languages) {
      test('$lang: all 15 L0 keys present and non-empty', () {
        final m = lines(lang);
        final missing = [for (final k in l0VoiceKeys) if ((m[k] ?? '').trim().isEmpty) k];
        expect(missing, isEmpty, reason: '$lang missing or empty: $missing');
      });

      test('$lang: "A circle!" (shp.circle) has no color word', () {
        final circle = lines(lang)['shp.circle']!.toLowerCase();
        for (final w in colorWords[lang]!) {
          expect(circle.contains(w), isFalse, reason: '$lang shp.circle "$circle" contains "$w"');
        }
      });

      test('$lang: col.red has no shape word, counts are numbers only', () {
        final m = lines(lang);
        final shapeWords = {
          'en': ['circle', 'square', 'triangle'],
          'pt-BR': ['círculo', 'circulo', 'quadrado', 'triângulo', 'triangulo'],
          'ja': ['まる', 'しかく', 'さんかく'],
        }[lang]!;
        for (final k in ['col.red', 'cnt.n.1', 'cnt.n.2', 'cnt.n.3', 'tot.3']) {
          for (final w in shapeWords) {
            expect(m[k]!.toLowerCase().contains(w), isFalse, reason: '$lang $k contains "$w"');
          }
        }
        for (final k in ['cnt.n.1', 'cnt.n.2', 'cnt.n.3', 'tot.3']) {
          for (final w in colorWords[lang]!) {
            expect(m[k]!.toLowerCase().contains(w), isFalse, reason: '$lang $k contains "$w"');
          }
        }
      });

      test('$lang: no failure language in any L0 line (AC-L0-6)', () {
        final m = lines(lang);
        for (final k in l0VoiceKeys) {
          for (final w in failureWords[lang]!) {
            expect(m[k]!.toLowerCase().contains(w), isFalse, reason: '$lang $k: "$w"');
          }
        }
      });

      test('$lang: one clip file per L0 voice key', () {
        final missing = [
          for (final k in l0VoiceKeys)
            if (!_isM4a('assets/audio/$lang/$k.m4a')) 'assets/audio/$lang/$k.m4a'
        ];
        expect(missing, isEmpty, reason: 'missing or not .m4a: $missing');
      });
    }

    test('ja: kana only, no kanji (SCOPE §7)', () {
      final m = lines('ja');
      final withKanji = [for (final k in l0VoiceKeys) if (hasKanji(m[k] ?? '')) k];
      expect(withKanji, isEmpty);
    });

    test('the three languages have the same L0 keys', () {
      final en = lines('en').keys.toSet();
      expect(lines('pt-BR').keys.toSet(), en);
      expect(lines('ja').keys.toSet(), en);
    });

    test('music and celebration sound exist once, shared by all languages', () {
      final missing = [
        for (final k in l0MusicKeys)
          if (!_isM4a('assets/audio/sfx/$k.m4a')) 'assets/audio/sfx/$k.m4a'
      ];
      expect(missing, isEmpty);
    });
  });
}

bool _isM4a(String path) {
  final f = File(path);
  if (!f.existsSync()) return false;
  final b = f.readAsBytesSync();
  // .m4a is an MP4 container: bytes 4..7 are "ftyp".
  return b.length >= 12 && ascii.decode(b.sublist(4, 8), allowInvalid: true) == 'ftyp';
}
