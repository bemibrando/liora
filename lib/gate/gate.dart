// Parental gate, step 2 (ADR-003 §3; LIO-62 §4): type a number written in
// words. No lockout, no counter, no timer, nothing saved.
import 'dart:convert';
import 'dart:math';

import '../engine/assets.dart';

/// Numbers in words for one language, from `assets/i18n/<lang>/gate.json`
/// (`gate.units.1–9`, `gate.tens.2–9`, `gate.join` with `{tens}` and
/// `{unit}`). The code has no number grammar of its own.
class GateWords {
  GateWords._(this._units, this._tens, this._join);

  final Map<int, String> _units;
  final Map<int, String> _tens;
  final String _join;

  /// Two digits, never a round ten (LIO-62 §4).
  final int min = 21;
  final int max = 99;

  static Future<GateWords> load(String lang, AssetReader read) async {
    final m = (jsonDecode(await read('assets/i18n/$lang/gate.json')) as Map).cast<String, String>();
    return GateWords._(
      {for (var d = 1; d <= 9; d++) d: m['gate.units.$d']!},
      {for (var d = 2; d <= 9; d++) d: m['gate.tens.$d']!},
      m['gate.join']!,
    );
  }

  /// Every number the gate can ask for.
  List<int> get numbers => [for (var n = min; n <= max; n++) if (n % 10 != 0) n];

  String wordsFor(int n) {
    if (n < min || n > max || n % 10 == 0) throw RangeError.value(n, 'n', 'not a gate number');
    return _join.replaceAll('{tens}', _tens[n ~/ 10]!).replaceAll('{unit}', _units[n % 10]!);
  }
}

enum GateOutcome { pending, opened, newNumber }

class GateChallenge {
  GateChallenge(this._words, this._random) {
    _number = _pick(null);
  }

  final GateWords _words;
  final Random _random;
  late int _number;
  String _entered = '';

  int get number => _number;
  String get words => _words.wordsFor(_number);
  String get entered => _entered;
  int get slots => 2;

  /// A number in range, never the same as [previous].
  int _pick(int? previous) {
    final all = _words.numbers;
    while (true) {
      final n = all[_random.nextInt(all.length)];
      if (n != previous) return n;
    }
  }

  GateOutcome type(int digit) {
    if (digit < 0 || digit > 9) throw RangeError.value(digit, 'digit');
    _entered += '$digit';
    if (_entered.length < slots) return GateOutcome.pending;
    final right = _entered == '$_number';
    _entered = '';
    if (right) return GateOutcome.opened;
    _number = _pick(_number);
    return GateOutcome.newNumber;
  }

  void delete() {
    if (_entered.isNotEmpty) _entered = _entered.substring(0, _entered.length - 1);
  }
}
