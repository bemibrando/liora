import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/painting.dart';

import 'liora.dart';

const languages = ['pt-BR', 'en', 'ja'];
const primaries = ['red', 'blue', 'yellow'];
const shapes = ['circle', 'square', 'triangle'];

/// Reads an asset straight from the repository (tests run from the package root).
Future<String> readAssetFile(String path) => File(path).readAsString();

/// Every JSON asset, loaded up front. Widget tests run in a fake-async zone
/// where real file IO never completes, so they use [mapReader] instead.
Map<String, String> preloadJsonAssets() {
  final out = <String, String>{};
  for (final f in Directory('assets').listSync(recursive: true).whereType<File>()) {
    if (f.path.endsWith('.json')) {
      out[f.path.replaceAll(r'\', '/')] = f.readAsStringSync();
    }
  }
  return out;
}

AssetReader mapReader(Map<String, String> files) => (String path) async {
      final s = files[path];
      if (s == null) throw StateError('asset not found: $path');
      return s;
    };

/// Lets pending futures and microtasks run (unit tests only).
Future<void> flush() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class FakeClock implements Clock {
  FakeClock([DateTime? start]) : _now = start ?? DateTime.utc(2026, 11, 29, 9);
  DateTime _now;
  @override
  DateTime now() => _now;
  void advance(Duration d) => _now = _now.add(d);
}

/// Records every line. A line "plays" until the test calls [finish].
/// Counts any line started while another is still playing as an overlap.
class FakeVoiceOut implements VoiceOut {
  final lines = <PhraseRequest>[];
  int overlaps = 0;
  int stops = 0;
  Completer<void>? _current;

  bool get isSpeaking => _current != null;

  @override
  Future<void> say(PhraseRequest line) {
    if (_current != null) overlaps++;
    lines.add(line);
    final c = Completer<void>();
    _current = c;
    return c.future;
  }

  void finish() {
    final c = _current;
    _current = null;
    c?.complete();
  }

  @override
  Future<void> stop() async {
    stops++;
    finish();
  }
}

bool isFixedLine(PhraseRequest r) =>
    r.style == PhraseStyle.invite ||
    r.style == PhraseStyle.reprompt ||
    r.style == PhraseStyle.celebrate;

bool isCountingLine(PhraseRequest r) =>
    r.style == PhraseStyle.number ||
    r.style == PhraseStyle.numberShape ||
    r.style == PhraseStyle.numberShapeColor;

/// The spoken content of one L1/L2 session, in order, without the fixed
/// lines (invite, reprompt, celebrate).
List<PhraseRequest> expectedL1Lines(String color, String shape) => [
      PhraseRequest(PhraseStyle.color, color: color),
      PhraseRequest(PhraseStyle.shape, shape: shape),
      for (var n = 1; n <= 3; n++) PhraseRequest(PhraseStyle.number, n: n),
      for (var n = 1; n <= 3; n++)
        PhraseRequest(PhraseStyle.numberShape, n: n, shape: shape),
      for (var n = 1; n <= 3; n++)
        PhraseRequest(PhraseStyle.numberShapeColor,
            n: n, shape: shape, color: color),
    ];

/// Safe area the tests require: system insets, then a margin of
/// max(24 dp, 6% of the shortest side of what is left).
Rect safeRect(Size size, EdgeInsets insets) {
  final r = insets.deflateRect(Offset.zero & size);
  return r.deflate(max(24.0, 0.06 * r.shortestSide));
}

bool insideRect(Rect inner, Rect outer, {double eps = 0.01}) =>
    inner.left >= outer.left - eps &&
    inner.top >= outer.top - eps &&
    inner.right <= outer.right + eps &&
    inner.bottom <= outer.bottom + eps;

bool anyOverlap(List<Rect> rects) {
  for (var i = 0; i < rects.length; i++) {
    for (var j = i + 1; j < rects.length; j++) {
      if (rects[i].deflate(0.01).overlaps(rects[j].deflate(0.01))) return true;
    }
  }
  return false;
}

/// Screen sizes from ADR-001 §8 (dp), with typical system insets.
const testScreens = <String, (Size, EdgeInsets)>{
  'phone portrait 360x640': (Size(360, 640), EdgeInsets.only(top: 24, bottom: 48)),
  'phone landscape 640x360': (Size(640, 360), EdgeInsets.only(left: 48, top: 24)),
  'tablet portrait 800x1280': (Size(800, 1280), EdgeInsets.only(top: 24, bottom: 48)),
  'tablet landscape 1280x800': (Size(1280, 800), EdgeInsets.only(top: 24, bottom: 48)),
};

class SpokenLine {
  SpokenLine(this.line, this.shapes);
  final PhraseRequest line;

  /// What was on screen while the line played.
  final List<ShapeOnScreen> shapes;
}

class TapRecord {
  TapRecord(this.shapesBefore, this.shapesAfter, this.whileSpeaking,
      this.linesBefore, this.linesAfter);
  final int shapesBefore, shapesAfter, linesBefore, linesAfter;
  final bool whileSpeaking;
}

class SessionLog {
  final spoken = <SpokenLine>[];
  final taps = <TapRecord>[];
  List<PhraseRequest> get contentLines =>
      [for (final s in spoken) if (!isFixedLine(s.line)) s.line];
}

/// Plays a session the way a child would: taps when the voice is quiet,
/// lets each voice line finish. With [chaos], it also taps while the voice
/// is speaking and finishes lines at random moments.
/// Stops when the session is completed and silent, or when [stopWhen] says so.
Future<SessionLog> driveSession(
  SessionRunner runner,
  FakeVoiceOut voice, {
  Random? chaos,
  bool Function(FakeVoiceOut voice)? stopWhen,
  int maxSteps = 3000,
}) async {
  final log = SessionLog();
  runner.start();
  await flush();
  for (var step = 0; step < maxSteps; step++) {
    final s = runner.state.value;
    if (stopWhen != null && stopWhen(voice)) return log;
    if (s.completed && !voice.isSpeaking) return log;
    final finishNow = voice.isSpeaking && (chaos == null || chaos.nextInt(3) == 0);
    if (finishNow) {
      log.spoken.add(SpokenLine(voice.lines.last, List.of(s.shapesOnScreen)));
      voice.finish();
    } else {
      final speaking = voice.isSpeaking;
      final before = s.shapesOnScreen.length;
      final linesBefore = voice.lines.length;
      runner.tap();
      await flush();
      log.taps.add(TapRecord(before, runner.state.value.shapesOnScreen.length,
          speaking, linesBefore, voice.lines.length));
      continue;
    }
    await flush();
  }
  throw StateError('session did not finish within $maxSteps steps');
}
