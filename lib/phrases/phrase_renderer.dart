import 'dart:convert';

import '../engine/assets.dart';
import 'phrase_request.dart';

class PhraseRenderError implements Exception {
  PhraseRenderError(this.message);
  final String message;
  @override
  String toString() => 'PhraseRenderError: $message';
}

class RenderedPhrase {
  const RenderedPhrase({required this.text, required this.audioKey, required this.assetPath});
  final String text;
  final String audioKey;
  final String assetPath;

  @override
  String toString() => 'RenderedPhrase($audioKey: $text)';
}

/// Turns a [PhraseRequest] into text and a clip path for one language, using
/// `assets/i18n/<lang>/lexicon.json` and `templates.json` (ADR-001 §3).
///
/// Templates contain `{n}`, `{shape}` and `{color}` placeholders, optionally
/// with a form: `{n:tsu}`, `{color:attr}`. A lexicon word is either a string
/// or a map of forms. Forms are looked up by, in order: the requested form,
/// the shape's grammatical gender, the plural category of `n`, then `base`.
class PhraseRenderer {
  PhraseRenderer(this.lang, this._lexicon, this._templates);

  static Future<PhraseRenderer> load(String lang, AssetReader read) async {
    Map<String, dynamic> json(String file) =>
        jsonDecode(file) as Map<String, dynamic>;
    return PhraseRenderer(
      lang,
      json(await read('assets/i18n/$lang/lexicon.json')),
      json(await read('assets/i18n/$lang/templates.json')),
    );
  }

  final String lang;
  final Map<String, dynamic> _lexicon;
  final Map<String, dynamic> _templates;

  static final _placeholder = RegExp(r'\{(n|shape|color)(?::([A-Za-z]+))?\}');

  RenderedPhrase render(PhraseRequest r) {
    final template = _templates[r.style.name];
    if (template is! String) {
      throw PhraseRenderError('$lang: no template for ${r.style.name}');
    }
    final gender = _genderOf(r.shape);
    final plural = _pluralOf(r.n);
    final text = template.replaceAllMapped(_placeholder, (m) {
      final slot = m.group(1)!;
      final form = m.group(2);
      final (section, key) = switch (slot) {
        'n' => ('number', r.n?.toString()),
        'shape' => ('shape', r.shape),
        _ => ('color', r.color),
      };
      if (key == null) {
        throw PhraseRenderError('$lang: ${r.style.name} needs a value for {$slot}');
      }
      final entry = (_lexicon[section] as Map<String, dynamic>?)?[key];
      if (entry == null) throw PhraseRenderError('$lang: no $section word "$key"');
      return _pick(entry, [?form, gender, plural, 'base'], '$section.$key');
    });
    return RenderedPhrase(
      text: text,
      audioKey: r.audioKey,
      assetPath: 'assets/audio/$lang/${r.audioKey}.m4a',
    );
  }

  String _genderOf(String? shape) {
    final fallback = (_lexicon['defaultGender'] as String?) ?? 'm';
    if (shape == null) return fallback;
    final entry = (_lexicon['shape'] as Map<String, dynamic>?)?[shape];
    if (entry is Map && entry['gender'] is String) return entry['gender'] as String;
    return fallback;
  }

  /// CLDR categories: en and pt use one/other for 1..10; ja has none.
  String _pluralOf(int? n) {
    if (_lexicon['plural'] == 'none') return 'other';
    return (n == null || n == 1) ? 'one' : 'other';
  }

  String _pick(Object? entry, List<String> keys, String where) {
    var value = entry;
    for (var depth = 0; depth < 4 && value is Map; depth++) {
      final map = value;
      final key = keys.firstWhere(map.containsKey, orElse: () => '');
      if (key.isEmpty) break;
      value = map[key];
    }
    if (value is String && value.isNotEmpty) return value;
    throw PhraseRenderError('$lang: no form of $where for $keys');
  }
}
