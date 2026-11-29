import 'dart:math';

import '../engine/lesson_repository.dart';
import '../engine/setup_resolver.dart';
import 'progress_doc.dart';
import 'progress_store.dart';

abstract interface class Clock {
  DateTime now();
}

class SystemClock implements Clock {
  const SystemClock();
  @override
  DateTime now() => DateTime.now().toUtc();
}

/// The session being played: which lesson, its saved setup, and whether it
/// is the lesson's 1st or 2nd session.
class ActiveSession {
  const ActiveSession({required this.lessonId, required this.setup, required this.sessionNumber});
  final String lessonId;
  final LessonSetup setup;
  final int sessionNumber;
}

/// Progression by completed sessions, never by days (ADR-001 §7).
class ProgressService {
  ProgressService(
    this._store,
    this._clock, {
    required LessonRepository lessons,
    required Random random,
    this.defaultLanguage = 'en',
  })  : _lessons = lessons,
        _random = random;

  final ProgressStore _store;
  final Clock _clock;
  final LessonRepository _lessons;
  final Random _random;

  /// Used until a language is chosen in the parent menu.
  final String defaultLanguage;

  String? _activeLessonId;

  /// The first lesson in catalog order that still needs sessions. When every
  /// lesson is done, the last one is played again.
  Future<String> currentLesson() async => _currentLesson(await _store.load());

  Future<String> _currentLesson(ProgressDoc doc) async {
    final ids = await _lessons.catalog();
    for (final id in ids) {
      final lesson = await _lessons.load(id);
      if (doc.sessionsCompleted(id) < lesson.sessions) return id;
    }
    return ids.last;
  }

  /// Starts the current lesson's next session. The lesson's setup is chosen
  /// the first time and saved right away, so it survives an unfinished session.
  Future<ActiveSession> startSession() async {
    final doc = await _store.load();
    final id = await _currentLesson(doc);
    var setup = doc.lessonSetup(id);
    if (setup == null) {
      final resolver = SetupResolver(await _lessons.palette());
      setup = resolver.resolve(await _lessons.load(id), doc, _random);
      doc.saveSetup(id, setup);
      await _store.save(doc);
    }
    _activeLessonId = id;
    return ActiveSession(lessonId: id, setup: setup, sessionNumber: doc.sessionsCompleted(id) + 1);
  }

  /// Counts the session started last. Called when the celebration starts.
  Future<void> completeSession() async {
    final doc = await _store.load();
    final id = _activeLessonId ?? await _currentLesson(doc);
    _activeLessonId = null;
    doc.addCompletedSession(id, _clock.now());
    await _store.save(doc);
  }

  /// Back to L1 with nothing completed and a new setup next time.
  Future<void> reset() async {
    final doc = await _store.load();
    doc.resetProfile();
    _activeLessonId = null;
    await _store.save(doc);
  }

  Future<String> language() async => (await _store.load()).language ?? defaultLanguage;

  Future<void> setLanguage(String lang) async {
    final doc = await _store.load();
    doc.language = lang;
    await _store.save(doc);
  }
}
