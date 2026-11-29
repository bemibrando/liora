import '../phrases/phrase_request.dart';

/// When a beat moves on to the next one.
enum Advance {
  /// After its line (if any) has finished and the child taps.
  onTap,

  /// As soon as its line (if any) has finished.
  onVoiceEnd,
}

/// What a beat changes on screen.
sealed class Visual {
  const Visual();
}

class ShowColor extends Visual {
  const ShowColor(this.color);
  final String color;
  @override
  bool operator ==(Object other) => other is ShowColor && other.color == color;
  @override
  int get hashCode => Object.hash('ShowColor', color);
  @override
  String toString() => 'ShowColor($color)';
}

class ShowShape extends Visual {
  const ShowShape(this.shape, this.color);
  final String shape;
  final String color;
  @override
  bool operator ==(Object other) => other is ShowShape && other.shape == shape && other.color == color;
  @override
  int get hashCode => Object.hash('ShowShape', shape, color);
  @override
  String toString() => 'ShowShape($shape, $color)';
}

class Clear extends Visual {
  const Clear();
  @override
  bool operator ==(Object other) => other is Clear;
  @override
  int get hashCode => 'Clear'.hashCode;
  @override
  String toString() => 'Clear()';
}

/// Adds one shape at the next free spot of the current round.
class AddShape extends Visual {
  const AddShape(this.shape, this.color);
  final String shape;
  final String color;
  @override
  bool operator ==(Object other) => other is AddShape && other.shape == shape && other.color == color;
  @override
  int get hashCode => Object.hash('AddShape', shape, color);
  @override
  String toString() => 'AddShape($shape, $color)';
}

/// Reserved for "point" counting (L5+). Not produced by L1–L2.
class HighlightShape extends Visual {
  const HighlightShape(this.index);
  final int index;
  @override
  bool operator ==(Object other) => other is HighlightShape && other.index == index;
  @override
  int get hashCode => Object.hash('HighlightShape', index);
  @override
  String toString() => 'HighlightShape($index)';
}

/// Reserved for color mixing (L3+). Not produced by L1–L2.
class Mix extends Visual {
  const Mix(this.a, this.b, this.into);
  final String a, b, into;
  @override
  bool operator ==(Object other) => other is Mix && other.a == a && other.b == b && other.into == into;
  @override
  int get hashCode => Object.hash('Mix', a, b, into);
  @override
  String toString() => 'Mix($a + $b = $into)';
}

class Celebrate extends Visual {
  const Celebrate();
  @override
  bool operator ==(Object other) => other is Celebrate;
  @override
  int get hashCode => 'Celebrate'.hashCode;
  @override
  String toString() => 'Celebrate()';
}

/// One step of a compiled session: what the screen shows, what the voice
/// says, and what the session waits for before the next beat.
class Beat {
  const Beat({this.visual, this.phrase, required this.advance});
  final Visual? visual;
  final PhraseRequest? phrase;
  final Advance advance;

  @override
  bool operator ==(Object other) =>
      other is Beat && other.visual == visual && other.phrase == phrase && other.advance == advance;
  @override
  int get hashCode => Object.hash(visual, phrase, advance);
  @override
  String toString() => 'Beat($visual, $phrase, ${advance.name})';
}
