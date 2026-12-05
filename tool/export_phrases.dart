// Writes build/phrases.json: every line any lesson can say, in every
// language, with its audio key, plus the recorded lines of the screens
// outside the class (assets/i18n/<lang>/voice.json, LIO-62 §6). Input for
// tool/voice/generate.py. Fails if a phrase has no text in some language
// (ADR-001 §3).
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

  final out = <Map<String, Object>>[];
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
  out.addAll(await _screenLines(problems));
  if (problems.isNotEmpty) {
    stderr.writeln(problems.join('\n'));
    exit(1);
  }
  await Directory('build').create(recursive: true);
  await File('build/phrases.json')
      .writeAsString(const JsonEncoder.withIndent(' ').convert(out));
  stdout.writeln('${out.length} clips -> build/phrases.json');
}

/// Clip id suffix of `welcome.say.<id>` for each language.
const _sayIds = {'pt-BR': 'ptBR', 'en': 'en', 'ja': 'ja'};

/// The child voice lines of the v6 screens. `picker.tile` is the animal clip
/// and `animal.sentence.*` are written forms, so neither gets its own clip.
/// Each `welcome.say.<id>` is said in its own language (voice `voiceLang`) and
/// the same file is copied into all three folders (`copyTo`).
Future<List<Map<String, Object>>> _screenLines(List<String> problems) async {
  Future<Map<String, String>> read(String lang) async =>
      (jsonDecode(await File('assets/i18n/$lang/voice.json').readAsString()) as Map)
          .cast<String, String>();
  final out = <Map<String, Object>>[];
  final byLang = {for (final l in languages) l: await read(l)};
  for (final lang in languages) {
    for (final e in byLang[lang]!.entries) {
      final key = e.key;
      if (key == 'picker.tile' || key.startsWith('animal.sentence.')) continue;
      if (key.startsWith('welcome.say.')) continue;
      if (e.value.trim().isEmpty) problems.add('$lang $key: empty');
      out.add({'lang': lang, 'key': key, 'text': e.value});
    }
  }
  for (final lang in languages) {
    final key = 'welcome.say.${_sayIds[lang]}';
    final text = byLang[lang]![key];
    if (text == null) {
      problems.add('$lang $key: missing');
      continue;
    }
    out.add({
      'lang': lang,
      'key': key,
      'text': text,
      'voiceLang': lang,
      'copyTo': [for (final l in languages) if (l != lang) l],
    });
  }
  return out;
}
