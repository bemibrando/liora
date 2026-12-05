import '../style/tokens.dart';

/// The child's age band (SCOPE.md §5.2): sets tap sizes and help timing.
enum AgeBand {
  /// Ages 1.5–3.
  toddler,

  /// Ages 3–5.
  preschool,

  /// Ages 5–8.
  early;

  /// Smallest touch target for this band (LIO-41).
  double get minTarget => switch (this) {
        AgeBand.toddler => LioraTokens.tapToddler,
        AgeBand.preschool => LioraTokens.tapPreschool,
        AgeBand.early => LioraTokens.tapEarly,
      };

  /// No touch for this long brings help (Eli's rule: about 8 s, 10–12 s for
  /// ages 1.5–3; AC-L0-5).
  Duration get helpAfter => this == AgeBand.toddler
      ? const Duration(seconds: 11)
      : const Duration(seconds: 8);
}
