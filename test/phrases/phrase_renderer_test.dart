import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

// Expected words, written out by hand from the approved plan (LIO-1) and
// ADR-001 lexicon. Index 0 = 1, index 1 = 2, index 2 = 3.
const _en = (
  numbers: ['one', 'two', 'three'],
  shapes: {
    'circle': ['circle', 'circles'],
    'square': ['square', 'squares'],
    'triangle': ['triangle', 'triangles'],
  },
  colors: {'red': 'red', 'blue': 'blue', 'yellow': 'yellow'},
);
const _pt = (
  numbers: ['um', 'dois', 'três'],
  shapes: {
    'circle': ['círculo', 'círculos'],
    'square': ['quadrado', 'quadrados'],
    'triangle': ['triângulo', 'triângulos'],
  },
  colors: {
    'red': ['vermelho', 'vermelhos'],
    'blue': ['azul', 'azuis'],
    'yellow': ['amarelo', 'amarelos'],
  },
);
const _ja = (
  bare: ['いち', 'に', 'さん'],
  tsu: ['ひとつ', 'ふたつ', 'みっつ'],
  shapes: {'circle': 'まる', 'square': 'しかく', 'triangle': 'さんかく'},
  attr: {'red': 'あかい', 'blue': 'あおい', 'yellow': 'きいろい'},
  base: {'red': 'あか', 'blue': 'あお', 'yellow': 'きいろ'},
);

String _expected(String lang, PhraseStyle style, int n, String s, String c) {
  final i = n - 1, plural = n == 1 ? 0 : 1;
  switch (lang) {
    case 'en':
      final num = _en.numbers[i], noun = _en.shapes[s]![plural];
      return switch (style) {
        PhraseStyle.number => num,
        PhraseStyle.numberShape => '$num $noun',
        _ => '$num ${_en.colors[c]} $noun',
      };
    case 'pt-BR':
      final num = _pt.numbers[i], noun = _pt.shapes[s]![plural];
      return switch (style) {
        PhraseStyle.number => num,
        PhraseStyle.numberShape => '$num $noun',
        _ => '$num $noun ${_pt.colors[c]![plural]}',
      };
    default:
      return switch (style) {
        PhraseStyle.number => _ja.bare[i],
        PhraseStyle.numberShape => '${_ja.shapes[s]} ${_ja.tsu[i]}',
        _ => '${_ja.attr[c]} ${_ja.shapes[s]} ${_ja.tsu[i]}',
      };
  }
}

void main() {
  final renderers = <String, PhraseRenderer>{};

  setUpAll(() async {
    for (final lang in languages) {
      renderers[lang] = await PhraseRenderer.load(lang, readAssetFile);
    }
  });

  String text(String lang, PhraseStyle style,
          {int? n, String? shape, String? color}) =>
      renderers[lang]!
          .render(PhraseRequest(style, n: n, shape: shape, color: color))
          .text;

  group('the exact lines from the plan (red circle)', () {
    test('en', () {
      expect([for (var n = 1; n <= 3; n++) text('en', PhraseStyle.number, n: n)],
          ['one', 'two', 'three']);
      expect([
        for (var n = 1; n <= 3; n++)
          text('en', PhraseStyle.numberShape, n: n, shape: 'circle')
      ], ['one circle', 'two circles', 'three circles']);
      expect([
        for (var n = 1; n <= 3; n++)
          text('en', PhraseStyle.numberShapeColor,
              n: n, shape: 'circle', color: 'red')
      ], ['one red circle', 'two red circles', 'three red circles']);
    });

    test('pt-BR', () {
      expect(
          [for (var n = 1; n <= 3; n++) text('pt-BR', PhraseStyle.number, n: n)],
          ['um', 'dois', 'três']);
      expect([
        for (var n = 1; n <= 3; n++)
          text('pt-BR', PhraseStyle.numberShape, n: n, shape: 'circle')
      ], ['um círculo', 'dois círculos', 'três círculos']);
      expect([
        for (var n = 1; n <= 3; n++)
          text('pt-BR', PhraseStyle.numberShapeColor,
              n: n, shape: 'circle', color: 'red')
      ], ['um círculo vermelho', 'dois círculos vermelhos', 'três círculos vermelhos']);
    });

    test('ja', () {
      expect([for (var n = 1; n <= 3; n++) text('ja', PhraseStyle.number, n: n)],
          ['いち', 'に', 'さん']);
      expect([
        for (var n = 1; n <= 3; n++)
          text('ja', PhraseStyle.numberShape, n: n, shape: 'circle')
      ], ['まる ひとつ', 'まる ふたつ', 'まる みっつ']);
      expect([
        for (var n = 1; n <= 3; n++)
          text('ja', PhraseStyle.numberShapeColor,
              n: n, shape: 'circle', color: 'red')
      ], ['あかい まる ひとつ', 'あかい まる ふたつ', 'あかい まる みっつ']);
    });
  });

  test('pt-BR plural and agreement spot checks', () {
    expect(text('pt-BR', PhraseStyle.numberShapeColor, n: 3, shape: 'square', color: 'blue'),
        'três quadrados azuis');
    expect(text('pt-BR', PhraseStyle.numberShapeColor, n: 1, shape: 'square', color: 'blue'),
        'um quadrado azul');
    expect(text('pt-BR', PhraseStyle.numberShapeColor, n: 2, shape: 'triangle', color: 'yellow'),
        'dois triângulos amarelos');
    expect(text('pt-BR', PhraseStyle.numberShapeColor, n: 1, shape: 'triangle', color: 'yellow'),
        'um triângulo amarelo');
  });

  // Full matrix: 3 languages x 3 colors x 3 shapes x numbers 1..3 x 3 styles.
  for (final lang in languages) {
    group('$lang matrix', () {
      for (final c in primaries) {
        for (final s in shapes) {
          test('$c $s', () {
            for (var n = 1; n <= 3; n++) {
              for (final style in [
                PhraseStyle.number,
                PhraseStyle.numberShape,
                PhraseStyle.numberShapeColor
              ]) {
                final req = switch (style) {
                  PhraseStyle.number => PhraseRequest(style, n: n),
                  PhraseStyle.numberShape => PhraseRequest(style, n: n, shape: s),
                  _ => PhraseRequest(style, n: n, shape: s, color: c),
                };
                expect(renderers[lang]!.render(req).text,
                    _expected(lang, style, n, s, c),
                    reason: '$lang $req');
              }
            }
          });
        }
      }

      test('color intro names the color', () {
        for (final c in primaries) {
          final t = text(lang, PhraseStyle.color, color: c);
          final word = switch (lang) {
            'en' => _en.colors[c]!,
            'pt-BR' => _pt.colors[c]![0],
            _ => _ja.base[c]!,
          };
          expect(t, contains(word));
        }
      });

      test('shape intro names the shape', () {
        for (final s in shapes) {
          final t = text(lang, PhraseStyle.shape, shape: s);
          final word = switch (lang) {
            'en' => _en.shapes[s]![0],
            'pt-BR' => _pt.shapes[s]![0],
            _ => _ja.shapes[s]!,
          };
          expect(t, contains(word));
        }
      });

      test('unknown words are an error, not a silent blank', () {
        expect(
            () => renderers[lang]!
                .render(const PhraseRequest(PhraseStyle.color, color: 'pink')),
            throwsA(isA<PhraseRenderError>()));
      });
    });
  }

  group('audio keys (file names of the clips)', () {
    test('match ADR-001 format', () {
      expect(const PhraseRequest(PhraseStyle.numberShapeColor,
              n: 3, shape: 'circle', color: 'red').audioKey,
          'nsc_3_circle_red');
      expect(const PhraseRequest(PhraseStyle.numberShape, n: 2, shape: 'square')
          .audioKey, 'ns_2_square');
      expect(const PhraseRequest(PhraseStyle.number, n: 1).audioKey, 'n_1');
      expect(const PhraseRequest(PhraseStyle.color, color: 'red').audioKey, 'c_red');
      expect(const PhraseRequest(PhraseStyle.shape, shape: 'circle').audioKey,
          's_circle');
      expect(const PhraseRequest(PhraseStyle.colorShape,
              shape: 'triangle', color: 'blue').audioKey,
          'cs_triangle_blue');
      expect(const PhraseRequest(PhraseStyle.invite).audioKey, 'invite');
      expect(const PhraseRequest(PhraseStyle.reprompt).audioKey, 'reprompt');
      expect(const PhraseRequest(PhraseStyle.celebrate).audioKey, 'celebrate');
    });

    test('are the same in every language; clip path is per language', () {
      const req = PhraseRequest(PhraseStyle.numberShapeColor,
          n: 2, shape: 'triangle', color: 'yellow');
      for (final lang in languages) {
        final r = renderers[lang]!.render(req);
        expect(r.audioKey, req.audioKey);
        expect(r.assetPath, 'assets/audio/$lang/${req.audioKey}.m4a');
      }
    });
  });
}
