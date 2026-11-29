import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

const fixedLines = [
  PhraseRequest(PhraseStyle.invite),
  PhraseRequest(PhraseStyle.reprompt),
  PhraseRequest(PhraseStyle.celebrate),
];

Set<String> clipNames(String lang) => {
      for (final f in Directory('assets/audio/$lang').listSync().whereType<File>())
        if (f.path.endsWith('.m4a')) f.uri.pathSegments.last
    };

void main() {
  late Set<PhraseRequest> phrases;
  final renderers = <String, PhraseRenderer>{};

  setUpAll(() async {
    final repo = LessonRepository(readAssetFile);
    final lessons = [for (final id in await repo.catalog()) await repo.load(id)];
    phrases = {...PhraseCatalog(await repo.palette()).enumerate(lessons), ...fixedLines};
    for (final lang in languages) {
      renderers[lang] = await PhraseRenderer.load(lang, readAssetFile);
    }
  });

  test('the phrase list covers every L1/L2 line for all 9 color x shape setups',
      () {
    for (final c in primaries) {
      for (final s in shapes) {
        expect(phrases, containsAll(expectedL1Lines(c, s)));
      }
    }
  });

  for (final lang in languages) {
    test('$lang: every phrase has text and a real audio clip', () {
      final problems = <String>[];
      for (final p in phrases) {
        final RenderedPhrase r;
        try {
          r = renderers[lang]!.render(p);
        } catch (e) {
          problems.add('$p: no text ($e)');
          continue;
        }
        if (r.text.trim().isEmpty) problems.add('$p: empty text');
        final clip = File(r.assetPath);
        if (!clip.existsSync()) {
          problems.add('$p: missing ${r.assetPath}');
          continue;
        }
        final bytes = clip.readAsBytesSync();
        // .m4a is an MP4 container: bytes 4..7 are "ftyp".
        if (bytes.length < 12 || ascii.decode(bytes.sublist(4, 8)) != 'ftyp') {
          problems.add('$p: ${r.assetPath} is not an .m4a file');
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }

  test('every language has the same set of clip files', () {
    final en = clipNames('en');
    expect(clipNames('pt-BR'), en);
    expect(clipNames('ja'), en);
  });

  test('every language defines the same templates and lexicon words', () {
    Map<String, dynamic> read(String lang, String file) =>
        jsonDecode(File('assets/i18n/$lang/$file').readAsStringSync())
            as Map<String, dynamic>;
    final enT = read('en', 'templates.json').keys.toSet();
    final enL = read('en', 'lexicon.json');
    for (final lang in languages) {
      expect(read(lang, 'templates.json').keys.toSet(), enT, reason: lang);
      final lex = read(lang, 'lexicon.json');
      for (final section in ['shape', 'color', 'number']) {
        expect((lex[section] as Map).keys.toSet(),
            (enL[section] as Map).keys.toSet(),
            reason: '$lang lexicon.$section');
      }
    }
  });

  test('report clips that no phrase uses (warning only)', () {
    final used = {for (final p in phrases) '${p.audioKey}.m4a'};
    final extra = clipNames('en').difference(used);
    if (extra.isNotEmpty) {
      // ignore: avoid_print
      print('Unused clips (not an error): ${extra.toList()..sort()}');
    }
  });
}
