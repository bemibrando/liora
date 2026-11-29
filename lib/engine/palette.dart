/// Named pools of colors and shapes, plus display colors (`palette.json`).
class Palette {
  Palette({
    required Map<String, List<String>> pools,
    Map<String, int> argb = const {},
  })  : _pools = pools,
        _argb = argb;

  factory Palette.fromJson(Map<String, dynamic> json) {
    final pools = <String, List<String>>{
      for (final e in (json['pools'] as Map<String, dynamic>).entries)
        e.key: List<String>.unmodifiable(e.value as List),
    };
    final argb = <String, int>{
      for (final e in ((json['colors'] as Map<String, dynamic>?) ?? const {}).entries)
        e.key: 0xFF000000 | int.parse((e.value as String).replaceFirst('#', ''), radix: 16),
    };
    return Palette(pools: pools, argb: argb);
  }

  final Map<String, List<String>> _pools;
  final Map<String, int> _argb;

  List<String> pool(String name) {
    final p = _pools[name];
    if (p == null) throw ArgumentError('unknown palette pool "$name"');
    return p;
  }

  bool hasPool(String name) => _pools.containsKey(name);

  /// Display color as 0xAARRGGBB, grey when unknown.
  int argbOf(String color) => _argb[color] ?? 0xFF9E9E9E;
}
