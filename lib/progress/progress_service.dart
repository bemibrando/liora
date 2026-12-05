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

/// Help and back taps on one step of a class (by step number), saved with
/// the completed class (AC-L0-5, AC-L0-8).
class StepCounts {
  const StepCounts({this.idleHelpCount = 0, this.backTapCount = 0});
  final int idleHelpCount;
  final int backTapCount;

  Map<String, int> toJson() => {'idleHelpCount': idleHelpCount, 'backTapCount': backTapCount};
}

/// `YYYY-MM-DD` of a local date.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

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

  /// Rest between two classes (board, l0-engineering-plan rev 2).
  static const restBetweenClasses = Duration(hours: 1);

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

  /// Counts the session started last, in one save. A class (L0) passes the
  /// day of its sticker and its per-step counts, so the class counts in the
  /// same write that places the sticker.
  Future<void> completeSession({DateTime? stickerDay, Map<int, StepCounts>? steps}) async {
    final doc = await _store.load();
    final id = _activeLessonId ?? await _currentLesson(doc);
    _activeLessonId = null;
    doc.addCompletedSession(id, _clock.now(),
        sticker: stickerDay == null ? null : dayKey(stickerDay),
        steps: steps == null
            ? null
            : {
                for (final e in (steps.entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
                  '${e.key}': e.value.toJson()
              });
    await _store.save(doc);
  }

  /// When Start is free again, or null if it is free now. Start rests for
  /// [restBetweenClasses] after a completed class. If the device clock was
  /// set back, the rest restarts from the earlier time and is saved, so Start
  /// is never locked for more than [restBetweenClasses] of clock time.
  Future<DateTime?> restUntil() async {
    final doc = await _store.load();
    final from = doc.restFrom;
    if (from == null) return null;
    final now = _clock.now();
    if (now.isBefore(from)) {
      doc.restFrom = now;
      await _store.save(doc);
      return now.add(restBetweenClasses);
    }
    final until = from.add(restBetweenClasses);
    return now.isBefore(until) ? until : null;
  }

  /// Days that have a sticker, as `YYYY-MM-DD` (local dates).
  Future<Set<String>> stickerDays() async => (await _store.load()).stickerDays.toSet();

  /// Back to the first lesson (L0) with nothing completed, no stickers, no
  /// rest, and a new setup next time.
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
