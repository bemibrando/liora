// What a child's home and the Progress tab read (ADR-003 §4). Everything is
// derived from that child's `classCompleted` events on every read; nothing
// (rest, stickers, counts) is stored as a timer or a number.
import '../profiles/profile_store.dart';
import '../progress/progress_doc.dart';
import '../progress/progress_service.dart';

/// The event type a finished class writes (ADR-003 §4).
const classCompletedEvent = 'classCompleted';

/// The rest after a class (SCOPE: Start sleeps for 1 hour for that child).
const restAfterClass = Duration(hours: 1);

sealed class HomeState {
  const HomeState();
}

final class Ready extends HomeState {
  const Ready();
}

final class Resting extends HomeState {
  const Resting(this.until);
  final DateTime until;
}

/// Never "learned" or "mastered".
enum ProgressStatus { notStarted, met, practised }

/// The only place the met / practised rule lives (CTO, LIO-64): met = at
/// least one class of the level, practised = every class it needs.
ProgressStatus progressStatusFor(int classesDone, int classesNeeded) {
  if (classesDone <= 0) return ProgressStatus.notStarted;
  if (classesDone >= classesNeeded) return ProgressStatus.practised;
  return ProgressStatus.met;
}

class ClassProgress {
  const ClassProgress({
    required this.lessonId,
    required this.classesDone,
    required this.classesNeeded,
    required this.status,
  });
  final String lessonId;
  final int classesDone;
  final int classesNeeded;
  final ProgressStatus status;
}

/// Days of one month with a sticker (a class finished that day, local time).
class StickerMonth {
  const StickerMonth(this.days);
  final Set<int> days;
}

/// The class count uses only the rolling rule (board, LIO-68): there is no
/// Sunday or Monday option.
enum WeekStart { last7Days }

/// Whole minutes left, rounded up, never below 1 (the grown-ups' pill).
int minutesLeft(DateTime until, DateTime now) {
  final micros = until.difference(now).inMicroseconds;
  final perMinute = Duration.microsecondsPerMinute;
  final m = (micros + perMinute - 1) ~/ perMinute;
  return m < 1 ? 1 : m;
}

DateTime _day(DateTime t) {
  final l = t.toLocal();
  return DateTime.utc(l.year, l.month, l.day);
}

/// The only 7-day rule (D-2026-12-04-C; edge from Eli, LIO-84/87): today plus
/// the 6 days before, by the device's local calendar date, counted by finish
/// time. A finish time in the future (clock set back) counts as today.
bool inLast7Days(DateTime finishedAt, DateTime now) {
  final days = _day(now).difference(_day(finishedAt)).inDays;
  return days <= 6;
}

abstract interface class ChildPlay {
  Future<HomeState> homeState(String childId);
  Future<ClassProgress> progress(String childId);
  Future<StickerMonth> stickers(String childId, int year, int month);
  Future<int> classesLast7Days(String childId, DateTime now);
}

/// [ChildPlay] over the profile store.
class StoreChildPlay implements ChildPlay {
  StoreChildPlay(this._store, {required Clock clock}) : _clock = clock;

  final ProfileStore _store;
  final Clock _clock;

  /// Lesson 0 is the only lesson for now; it needs 2 classes.
  static const lessonId = 'L0';
  static const classesNeeded = 2;

  /// Finish times of the child's completed classes.
  Future<List<(String, DateTime)>> _classes(String childId) async {
    final doc = await _store.progressFor(childId).load();
    final profile = (doc.toJson()['profiles'] as Map)[ProgressDoc.profileId] as Map;
    return [
      for (final e in (profile['events'] as List?) ?? const [])
        if (e is Map && e['type'] == classCompletedEvent && e['at'] is String)
          if (DateTime.tryParse(e['at'] as String) case final at?) ('${e['lessonId'] ?? lessonId}', at),
    ];
  }

  @override
  Future<HomeState> homeState(String childId) async {
    final classes = await _classes(childId);
    if (classes.isEmpty) return const Ready();
    final last = classes.map((c) => c.$2).reduce((a, b) => a.isAfter(b) ? a : b);
    final now = _clock.now();
    var until = last.add(restAfterClass);
    // A clock set back never makes the rest longer than one hour.
    final longest = now.add(restAfterClass);
    if (until.isAfter(longest)) until = longest;
    return now.isBefore(until) ? Resting(until) : const Ready();
  }

  @override
  Future<ClassProgress> progress(String childId) async {
    final done = (await _classes(childId)).where((c) => c.$1 == lessonId).length;
    return ClassProgress(
      lessonId: lessonId,
      classesDone: done,
      classesNeeded: classesNeeded,
      status: progressStatusFor(done, classesNeeded),
    );
  }

  @override
  Future<StickerMonth> stickers(String childId, int year, int month) async => StickerMonth({
        for (final (_, at) in await _classes(childId))
          if (at.toLocal() case final l when l.year == year && l.month == month) l.day,
      });

  @override
  Future<int> classesLast7Days(String childId, DateTime now) async =>
      (await _classes(childId)).where((c) => inLast7Days(c.$2, now)).length;

  /// The Progress tab's count, as of now.
  Future<int> classesThisWeek(String childId, {WeekStart weekStart = WeekStart.last7Days}) =>
      classesLast7Days(childId, _clock.now());
}
