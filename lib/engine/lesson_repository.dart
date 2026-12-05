import 'dart:convert';

import '../phrases/phrase_request.dart';
import 'assets.dart';
import 'lesson.dart';
import 'palette.dart';

/// Loads and validates lesson files from `assets/lessons/`.
class LessonRepository {
  LessonRepository(this.read);

  /// Also used by the UI for its own per-language text files.
  final AssetReader read;

  static const _dir = 'assets/lessons';
  final _defs = <String, Future<LessonDef>>{};
  Future<Palette>? _palette;

  /// Lesson ids in catalog order, skipping any whose file is missing.
  Future<List<String>> catalog() async {
    final json = await _readJson('$_dir/catalog.json');
    final ids = (json['lessons'] as List).cast<String>();
    final out = <String>[];
    for (final id in ids) {
      try {
        await read('$_dir/$id.json');
        out.add(id);
      } catch (_) {
        // Listed but not shipped yet.
      }
    }
    return out;
  }

  Future<Palette> palette() => _palette ??=
      _readJson('$_dir/palette.json').then(Palette.fromJson);

  Future<LessonDef> load(String id) => _defs[id] ??= _load(id).catchError(
      (Object e) {
        _defs.remove(id);
        throw e;
      });

  Future<LessonDef> _load(String id) async {
    final merged = await _resolveExtends(id, <String>{});
    return _parse(id, merged);
  }

  Future<Map<String, dynamic>> _readJson(String path) async {
    final text = await read(path);
    try {
      final v = jsonDecode(text);
      if (v is! Map<String, dynamic>) throw const FormatException('not an object');
      return v;
    } on FormatException catch (e) {
      throw LessonFormatError('$path: ${e.message}');
    }
  }

  /// Merges a lesson over the lesson it `extends`: setup slots and params
  /// are overridden one by one, other fields replace the parent's.
  Future<Map<String, dynamic>> _resolveExtends(String id, Set<String> seen) async {
    if (!seen.add(id)) throw LessonFormatError('$id: extends loop');
    final Map<String, dynamic> raw;
    try {
      raw = await _readJson('$_dir/$id.json');
    } on LessonFormatError {
      rethrow;
    } catch (e) {
      throw LessonFormatError('$id: cannot read file ($e)');
    }
    final parentId = raw['extends'];
    if (parentId == null) return raw;
    if (parentId is! String) throw LessonFormatError('$id: "extends" must be a lesson id');
    final parent = await _resolveExtends(parentId, seen);
    return {
      ...parent,
      ...raw,
      'setup': {...?_map(parent['setup']), ...?_map(raw['setup'])},
      'params': {...?_map(parent['params']), ...?_map(raw['params'])},
    }..remove('extends');
  }

  static Map<String, dynamic>? _map(Object? v) => v is Map<String, dynamic> ? v : null;

  LessonDef _parse(String id, Map<String, dynamic> j) {
    Never bad(String what) => throw LessonFormatError('$id: $what');

    if (j['id'] != id) bad('"id" must be "$id"');
    final sessions = j['sessions'];
    if (sessions is! int || sessions < 1) bad('"sessions" must be a positive number');

    final engine = j['engine'] ?? LessonDef.session;
    if (engine == LessonDef.classEngine) {
      if (j['steps'] is! List || (j['steps'] as List).isEmpty) bad('"steps" must be a non-empty list');
      return LessonDef(
          id: id, sessions: sessions, params: const {}, setup: const {}, steps: const [],
          engine: LessonDef.classEngine);
    }
    if (engine != LessonDef.session) bad('unknown engine "$engine"');

    final setup = <String, SlotDef>{};
    for (final e in (_map(j['setup']) ?? const <String, dynamic>{}).entries) {
      final s = _map(e.value) ?? bad('setup "${e.key}" must be an object');
      final kind = s['kind'], from = s['from'];
      if (kind != 'color' && kind != 'shape') bad('setup "${e.key}": unknown kind "$kind"');
      if (from is! String) bad('setup "${e.key}": "from" must be a pool name');
      setup[e.key] = SlotDef(
          kind: kind as String,
          from: from,
          notIn: ((s['notIn'] as List?) ?? const []).cast<String>());
    }

    PhraseStyle style(Map<String, dynamic> step, PhraseStyle fallback) {
      final say = step['say'];
      if (say == null) return fallback;
      final s = say is String ? PhraseStyle.byName(say) : null;
      if (s == null || s.isFixed) bad('unknown say style "$say"');
      return s;
    }

    String ref(Map<String, dynamic> step, String field) {
      final v = step[field];
      if (v is! String) bad('step "${step['do']}" needs "$field"');
      return v;
    }

    final rawSteps = j['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) bad('"steps" must be a non-empty list');
    final steps = <StepDef>[];
    for (final raw in rawSteps) {
      final step = _map(raw) ?? bad('each step must be an object');
      steps.add(switch (step['do']) {
        'introColor' => IntroColorStep(ref(step, 'color')),
        'introShape' => IntroShapeStep(
            ref(step, 'shape'), ref(step, 'color'), style(step, PhraseStyle.shape)),
        'clear' => const ClearStep(),
        'count' => CountStep(ref(step, 'shape'), ref(step, 'color'),
            _checkTo(step['to'], bad), style(step, PhraseStyle.number)),
        'celebrate' => const CelebrateStep(),
        _ => bad('unknown step "${step['do']}"'),
      });
    }

    return LessonDef(
      id: id,
      sessions: sessions,
      params: Map.unmodifiable(_map(j['params']) ?? const {}),
      setup: Map.unmodifiable(setup),
      steps: List.unmodifiable(steps),
    );
  }

  static Object _checkTo(Object? to, Never Function(String) bad) {
    if (to is int && to >= 1) return to;
    if (to is String && to.startsWith(r'$')) return to;
    if (to is Map && to['randomInt'] is List && (to['randomInt'] as List).length == 2) {
      return to;
    }
    bad('count "to" must be a number, "\$param" or {"randomInt": [min, max]}');
  }
}
