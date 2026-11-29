/// What the voice should say, independent of the language.
enum PhraseStyle {
  number,
  shape,
  color,
  colorShape,
  numberShape,
  numberShapeColor,
  invite,
  reprompt,
  celebrate;

  static PhraseStyle? byName(String name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }

  /// Fixed lines have no words to fill in.
  bool get isFixed => this == invite || this == reprompt || this == celebrate;

  bool get usesNumber => this == number || this == numberShape || this == numberShapeColor;
  bool get usesShape =>
      this == shape || this == colorShape || this == numberShape || this == numberShapeColor;
  bool get usesColor => this == color || this == colorShape || this == numberShapeColor;
}

/// One spoken line. Carries only the fields its style uses, so equal lines
/// have equal audio keys.
class PhraseRequest {
  const PhraseRequest(this.style, {this.n, this.shape, this.color});

  /// Builds a request for [style], dropping fields the style does not use.
  factory PhraseRequest.forStyle(PhraseStyle style, {int? n, String? shape, String? color}) =>
      PhraseRequest(style,
          n: style.usesNumber ? n : null,
          shape: style.usesShape ? shape : null,
          color: style.usesColor ? color : null);

  final PhraseStyle style;
  final int? n;
  final String? shape;
  final String? color;

  /// The clip file name (without extension). The same in every language.
  String get audioKey => switch (style) {
        PhraseStyle.number => 'n_$n',
        PhraseStyle.shape => 's_$shape',
        PhraseStyle.color => 'c_$color',
        PhraseStyle.colorShape => 'cs_${shape}_$color',
        PhraseStyle.numberShape => 'ns_${n}_$shape',
        PhraseStyle.numberShapeColor => 'nsc_${n}_${shape}_$color',
        PhraseStyle.invite || PhraseStyle.reprompt || PhraseStyle.celebrate => style.name,
      };

  @override
  bool operator ==(Object other) =>
      other is PhraseRequest &&
      other.style == style &&
      other.n == n &&
      other.shape == shape &&
      other.color == color;

  @override
  int get hashCode => Object.hash(style, n, shape, color);

  @override
  String toString() => 'PhraseRequest($audioKey)';
}
