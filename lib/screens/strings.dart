// Every user-facing word of the v6 screens comes from Noa's files
// (`assets/i18n/<lang>/{voice,gate,screens}.json`, LIO-62). Never a literal.
import 'dart:convert';

import '../engine/assets.dart';
import '../profiles/age.dart';
import '../profiles/child_profile.dart';

const v6Languages = ['pt-BR', 'en', 'ja'];

/// `pt-BR` → `ptBR`: the id used by `lang.<id>`, `welcome.say.<id>` and the
/// widget keys.
String langId(String code) => code == 'pt-BR' ? 'ptBR' : code;

/// One of the three languages for a phone language tag (`pt_BR`, `ja-JP` …).
String supportedLanguage(String tag) {
  final t = tag.toLowerCase();
  if (t.startsWith('pt')) return 'pt-BR';
  if (t.startsWith('ja')) return 'ja';
  return 'en';
}

class Strings {
  Strings._(this.lang, this._m);

  final String lang;
  final Map<String, String> _m;

  static const files = ['voice.json', 'gate.json', 'screens.json'];

  static Future<Strings> load(String lang, AssetReader read) async {
    final m = <String, String>{};
    for (final f in files) {
      m.addAll((jsonDecode(await read('assets/i18n/$lang/$f')) as Map).cast<String, String>());
    }
    return Strings._(lang, m);
  }

  /// The text for [key] with `{placeholders}` filled. A missing key shows
  /// the key itself, so it is visible in testing and never crashes.
  String t(String key, [Map<String, Object> values = const {}]) {
    var s = _m[key] ?? key;
    values.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  bool has(String key) => _m.containsKey(key);

  String langName(String code) => t('lang.${langId(code)}');
  String band(AgeBand b) => t('band.${b.name}');
  String animal(Animal a) => t('animal.${a.name}');

  /// The content files have no month names yet (asked of Noa), so months
  /// are numbers.
  String month(int m) => '$m';

  /// A full date with numbers only, in an order that can't be misread:
  /// day/month/year in pt-BR, year-month-day in EN (no month names yet).
  String date(FullDate b) => switch (lang) {
        'ja' => '${b.year}年${b.month}月${b.day}日',
        'pt-BR' => '${b.day}/${b.month}/${b.year}',
        _ => '${b.year}-${b.month}-${b.day}',
      };
}
