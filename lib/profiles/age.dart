import '../theme/tokens.dart';
import 'child_profile.dart';

/// A child's birthday (ADR-003 §7). Read only through [ageBandFor],
/// [isUnderOneAndHalf] and the parent-area formatter, so a month-and-year
/// birthday (LIO-58) could be added as another subtype with no store change.
sealed class Birthday {
  const Birthday();
}

final class FullDate extends Birthday {
  const FullDate(this.year, this.month, this.day);
  final int year, month, day;

  @override
  bool operator ==(Object other) =>
      other is FullDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => 'FullDate($year-$month-$day)';
}

/// Size bands from SCOPE §5.2.
enum AgeBand { toddler, preschool, early }

/// Completed months between [b] and the calendar date of [today].
/// [today] is used as given: the screens pass the device's local date.
int completedMonths(Birthday b, DateTime today) => switch (b) {
      FullDate(:final year, :final month, :final day) =>
        (today.year - year) * 12 + (today.month - month) - (today.day < day ? 1 : 0),
    };

/// The only age rule (board, LIO-68): under 3 → toddler, 3 to under 5 →
/// preschool, 5 and up → early. Under 1½ is toddler, over 8 stays early;
/// no age is ever refused.
AgeBand ageBandFor(Birthday b, DateTime today) {
  final m = completedMonths(b, today);
  if (m < 36) return AgeBand.toddler;
  if (m < 60) return AgeBand.preschool;
  return AgeBand.early;
}

/// Under 1½: fewer than 18 completed months, counted like [ageBandFor]
/// (board, LIO-68, D-2026-12-04-A).
bool isUnderOneAndHalf(Birthday b, DateTime today) => completedMonths(b, today) < 18;

/// The v8 age note shows only for an entered under-1½ birthday of a child
/// who has not seen it yet (`v8-design` §1).
bool showAgeNote({required Birthday? entered, required bool ageNoteSeen, required DateTime today}) =>
    entered != null && !ageNoteSeen && isUnderOneAndHalf(entered, today);

/// The flag written on Continue or Save: once true, it stays true.
bool ageNoteSeenAfterSave({required bool before, required Birthday saved, required DateTime today}) =>
    before || isUnderOneAndHalf(saved, today);

/// The birthday year list: this year back 100 years, newest first (board,
/// LIO-77). Computed every time, never a constant year.
List<int> birthdayYears(DateTime today) => [for (var y = today.year; y >= today.year - 100; y--) y];

/// Completed years, for the band sentence on Add child and Edit.
int ageInYears(Birthday b, DateTime today) {
  final m = completedMonths(b, today);
  return m < 0 ? 0 : m ~/ 12;
}

/// The band of the youngest live child: shared screens (picker, its gate)
/// use it. With no child, the biggest targets.
AgeBand sharedBand(Iterable<ChildProfile> live, DateTime today) {
  var band = AgeBand.early;
  var any = false;
  for (final p in live) {
    if (p.needsDetails) continue;
    any = true;
    final b = ageBandFor(p.birthday, today);
    if (b.index < band.index) band = b;
  }
  return any ? band : AgeBand.toddler;
}

/// Smallest child tap target for a band (LIO-41).
double minTap(AgeBand b) => switch (b) {
      AgeBand.toddler => LioraTokens.tapToddler,
      AgeBand.preschool => LioraTokens.tapPreschool,
      AgeBand.early => LioraTokens.tapEarly,
    };
