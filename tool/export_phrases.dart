// Writes build/phrases.json: every line any lesson can say, in every
// language, with its audio key. Input for tool/voice/generate.py.
// Fails if a phrase has no text in some language (ADR-001 §3).
//
//   dart run tool/export_phrases.dart
import 'dart:convert';
import 'dart:io';

import 'package:liora/engine/lesson_repository.dart';
import 'package:liora/phrases/phrase_catalog.dart';
import 'package:liora/phrases/phrase_renderer.dart';

const languages = ['pt-BR', 'en', 'ja'];

Future<void> main() async {
  final repo = LessonRepository((path) => File(path).readAsString());
  final lessons = [for (final id in await repo.catalog()) await repo.load(id)];
  final phrases = PhraseCatalog(await repo.palette()).enumerate(lessons).toList()
    ..sort((a, b) => a.audioKey.compareTo(b.audioKey));

  final out = <Map<String, String>>[];
  final problems = <String>[];
  for (final lang in languages) {
    final renderer = await PhraseRenderer.load(lang, (path) => File(path).readAsString());
    for (final p in phrases) {
      try {
        final r = renderer.render(p);
        out.add({'lang': lang, 'key': r.audioKey, 'text': r.text});
      } on PhraseRenderError catch (e) {
        problems.add('$lang ${p.audioKey}: $e');
      }
    }
  }
  if (problems.isNotEmpty) {
    stderr.writeln(problems.join('\n'));
    exit(1);
  }
  await Directory('build').create(recursive: true);
  await File('build/phrases.json')
      .writeAsString(const JsonEncoder.withIndent(' ').convert(out));
  stdout.writeln('${phrases.length} phrases x ${languages.length} languages '
      '-> build/phrases.json');
}
