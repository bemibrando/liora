// Harness for the L0 class widget tests (contract_l0.md).
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'l0_data.dart';
import 'liora_l0.dart';

export 'l0_data.dart';
export 'liora_l0.dart';

final _assets = preloadJsonAssets();
AssetReader get l0Assets => mapReader(_assets);

// ---------------------------------------------------------------------------
// Clips
// ---------------------------------------------------------------------------
class ClipPlay {
  ClipPlay(this.id, this.lang, this.at, this.step);
  final String id, lang;
  final Duration at;

  /// The step on screen when the clip started.
  final int? step;
  Duration? endedAt;
  bool stopped = false;
  @override
  String toString() => '$id@${at.inMilliseconds}ms(step $step)';
}

/// Records every clip. With [lengths], a clip ends by itself after its length
/// (fake time); without, it plays until the test calls [finishVoice] or the app
/// calls [stop]. A voice clip that starts while another voice clip is playing is
/// an overlap (music under a voice line is fine).
class FakeClipOut implements ClipOut {
  FakeClipOut({required this.now, required this.stepNow, this.lengths});
  final Duration Function() now;
  final int? Function() stepNow;
  final Map<String, double>? lengths;

  final plays = <ClipPlay>[];
  final overlapsAt = <ClipPlay>[];
  int stops = 0;
  final _open = <ClipPlay, Completer<void>>{};
  final _timers = <ClipPlay, Timer>{};

  int get voiceOverlaps => overlapsAt.length;
  List<String> get ids => [for (final p in plays) p.id];
  List<ClipPlay> get voicePlays => [for (final p in plays) if (!isMusicClip(p.id)) p];
  List<String> get voiceIds => [for (final p in voicePlays) p.id];
  bool get voicePlaying => _open.keys.any((p) => !isMusicClip(p.id));

  @override
  Future<void> play(String clipId, {required String lang}) {
    final p = ClipPlay(clipId, lang, now(), stepNow());
    if (!isMusicClip(clipId) && voicePlaying) overlapsAt.add(p);
    plays.add(p);
    final c = Completer<void>();
    _open[p] = c;
    final len = lengths?[clipId];
    if (len != null) {
      _timers[p] = Timer(Duration(milliseconds: (len * 1000).round()), () => _end(p));
    }
    return c.future;
  }

  void _end(ClipPlay p, {bool stopped = false}) {
    _timers.remove(p)?.cancel();
    final c = _open.remove(p);
    if (c == null) return;
    p.endedAt = now();
    p.stopped = stopped;
    c.complete();
  }

  /// Ends every voice clip that is playing now (manual mode).
  void finishVoice() {
    for (final p in _open.keys.where((p) => !isMusicClip(p.id)).toList()) {
      _end(p);
    }
  }

  @override
  Future<void> stop() async {
    stops++;
    for (final p in _open.keys.toList()) {
      _end(p, stopped: true);
    }
  }

  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
  }
}

// ---------------------------------------------------------------------------
// Progress store that keeps every saved version
// ---------------------------------------------------------------------------
class RecordingStore implements ProgressStore {
  RecordingStore([ProgressDoc? initial]) : _inner = InMemoryProgressStore(initial);
  final InMemoryProgressStore _inner;
  final saves = <Map<String, dynamic>>[];
  final saveTimes = <Duration>[];
  Duration Function() now = () => Duration.zero;

  @override
  Future<ProgressDoc> load() => _inner.load();

  @override
  Future<void> save(ProgressDoc doc) async {
    saves.add(doc.toJson());
    saveTimes.add(now());
    await _inner.save(doc);
  }
}

Map<String, dynamic> profileOf(Map<String, dynamic> doc) =>
    doc['profiles']['default'] as Map<String, dynamic>;

int sessionsOf(Map<String, dynamic> doc, String lessonId) =>
    ((profileOf(doc)['lessons'] as Map)[lessonId] as Map?)?['sessionsCompleted'] as int? ?? 0;

List<Map<String, dynamic>> eventsOf(Map<String, dynamic> doc) =>
    [for (final e in profileOf(doc)['events'] as List) (e as Map).cast<String, dynamic>()];

/// A saved doc where L0 is already done (2 classes), so the app is on L1.
ProgressDoc l0Done() => ProgressDoc.fromJson({
      'schemaVersion': 1,
      'deviceId': '00000000000000000000000000000003',
      'settings': <String, dynamic>{},
      'profiles': {
        'default': {
          'lessons': {
            'L0': {'setup': <String, dynamic>{}, 'setupSeed': 0, 'sessionsCompleted': 2},
          },
          'events': <Object>[],
        },
      },
    });

// ---------------------------------------------------------------------------
// The class on screen
// ---------------------------------------------------------------------------
const rootKey = Key('l0-test-root');

class L0Harness {
  L0Harness._(this.tester, this.size, this.lang, this.band);
  final WidgetTester tester;
  final Size size;
  final String lang;
  final AgeBand band;
  late final FakeClipOut clips;
  late final RecordingStore store;
  late final ProgressService progress;
  late final FakeClock clock;
  late final L0Lesson lesson;
  var elapsed = Duration.zero;
  final homeAt = <Duration>[];

  /// When each step first appeared (by step number, every time it appeared).
  final stepStarts = <int, List<Duration>>{};
  final visited = <int>[];

  bool get home => homeAt.isNotEmpty;

  int? get step {
    for (var n = 1; n <= 9; n++) {
      if (find.byKey(Key('l0-step-$n')).evaluate().isNotEmpty) return n;
    }
    return null;
  }

  final _timeline = <(int, Duration)>[];

  void _noteStep() {
    final s = step;
    if (s != null && (visited.isEmpty || visited.last != s)) {
      visited.add(s);
      _timeline.add((s, elapsed));
      stepStarts.putIfAbsent(s, () => []).add(elapsed);
    }
  }

  /// The step that was on screen at time [t].
  int? stepAt(Duration t) {
    int? out;
    for (final (s, at) in _timeline) {
      if (at > t) break;
      out = s;
    }
    return out;
  }

  /// Advances fake time in small slices and keeps the fake clock in step.
  Future<void> wait(Duration d, {Duration slice = const Duration(milliseconds: 50)}) async {
    var left = d;
    while (left > Duration.zero) {
      // While playing forward in manual mode, lines of earlier steps end at once;
      // the target step's own line keeps playing for the test to control.
      if (_navTarget != null && clips.lengths == null && step != _navTarget) {
        clips.finishVoice();
      }
      final s = left < slice ? left : slice;
      clock.advance(s);
      elapsed += s;
      await tester.pump(s);
      _noteStep();
      left -= s;
    }
  }

  /// Waits until [done] or fails after [timeout].
  Future<void> waitUntil(bool Function() done,
      {Duration timeout = const Duration(seconds: 30), String what = 'condition'}) async {
    final end = elapsed + timeout;
    while (!done()) {
      if (elapsed >= end) fail('timed out after $timeout waiting for $what (step $step)');
      await wait(const Duration(milliseconds: 50));
    }
  }

  Future<void> waitStep(int n, {Duration timeout = const Duration(seconds: 30)}) =>
      waitUntil(() => step == n, timeout: timeout, what: 'step $n');

  Offset get leftPoint => Offset(size.width * 0.25, size.height * 0.5);
  Offset get rightPoint => Offset(size.width * 0.75, size.height * 0.5);

  Future<void> tapAt(Offset p) async {
    await tester.tapAt(p);
    await wait(const Duration(milliseconds: 50));
  }

  Future<void> tapLeft() => tapAt(leftPoint);
  Future<void> tapRight() => tapAt(rightPoint);

  /// Time since the current step appeared.
  Duration get inStep => elapsed - stepStarts[step]!.last;

  /// Waits until the side-tap guard of the current step is over and its voice
  /// line has ended (in manual mode it ends the line).
  Future<void> calm() async {
    if (clips.lengths == null) clips.finishVoice();
    await waitUntil(() => !clips.voicePlaying, what: 'voice to end');
    if (inStep < const Duration(milliseconds: 700)) {
      await wait(const Duration(milliseconds: 700) - inStep);
    }
  }

  List<Rect> shapeRects() => [
        for (final e in find
            .byWidgetPredicate((w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('l0-shape-'))
            .evaluate())
          tester.getRect(find.byWidget(e.widget))
      ];

  int get circles => shapeRects().length;

  bool has(String key) => find.byKey(Key(key)).evaluate().isNotEmpty;

  /// Plays one count step like a calm child: touch, wait for the number, three times.
  Future<void> countToThree({List<Offset>? at}) async {
    final s = step!;
    final points = at ??
        [Offset(30, size.height - 30), Offset(size.width - 30, size.height - 30), size.center(Offset.zero)];
    for (var i = 0; i < 3; i++) {
      await calm();
      await tapAt(points[i % points.length]);
    }
    await waitUntil(() => step != s, what: 'count step $s to end');
  }

  int? _navTarget;

  /// Plays forward like a calm child until step [n] is on screen.
  Future<void> playTo(int n) async {
    _navTarget = n;
    try {
      await _playTo(n);
    } finally {
      _navTarget = null;
    }
  }

  Future<void> _playTo(int n) async {
    while (step != n) {
      final s = step;
      if (s == null) fail('no step on screen (home: $home)');
      if (s > n) fail('passed step $n (now $s)');
      switch (s) {
        case 2 || 3 || 5 || 6:
          await calm();
          await tapRight();
          await waitUntil(() => step != s, what: 'leave step $s');
        case 4 || 7:
          await countToThree();
        case 9:
          await calm();
          await tapToday();
        default:
          if (clips.lengths == null) clips.finishVoice();
          await wait(const Duration(milliseconds: 100));
      }
    }
  }

  Future<void> tapToday() async {
    await tester.tap(find.byKey(const Key('l0-today')));
    await wait(const Duration(milliseconds: 50));
  }

  /// Plays the whole class to home.
  Future<void> playAll() async {
    await playTo(9);
    await calm();
    await tapToday();
    await waitUntil(() => home, what: 'home');
  }

  /// Ends the test cleanly: no timers left.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    clips.dispose();
    await tester.pump(const Duration(seconds: 1));
  }

  // --- pixels -------------------------------------------------------------
  Future<List<Color>> pixels({double ratio = 0.25}) async {
    final ro = tester.renderObject<RenderRepaintBoundary>(find.byKey(rootKey));
    final image = (await tester.runAsync(() => ro.toImage(pixelRatio: ratio)))!;
    final data = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    final out = <Color>[];
    for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
      out.add(Color.fromARGB(data.getUint8(i + 3), data.getUint8(i), data.getUint8(i + 1),
          data.getUint8(i + 2)));
    }
    image.dispose();
    return out;
  }

  Future<double> fractionNear(Color c, {double tolerance = 60}) async {
    final px = await pixels();
    return px.where((p) => colorDistance(p, c) <= tolerance).length / px.length;
  }

  /// Share of the pixels inside [r] (logical coordinates) that are close to [c].
  Future<double> fractionNearIn(Rect r, Color c, {double tolerance = 40}) async {
    const ratio = 0.5;
    final px = await pixels(ratio: ratio);
    final w = (size.width * ratio).round();
    var inside = 0, near = 0;
    for (var i = 0; i < px.length; i++) {
      final p = Offset((i % w + 0.5) / ratio, (i ~/ w + 0.5) / ratio);
      if (!r.contains(p)) continue;
      inside++;
      if (colorDistance(px[i], c) <= tolerance) near++;
    }
    return inside == 0 ? 0 : near / inside;
  }

  // --- text ---------------------------------------------------------------
  /// Every visible string under the class (icon-font glyphs excluded).
  List<String> texts() {
    final out = <String>[];
    for (final e in find
        .descendant(of: find.byKey(rootKey), matching: find.byType(RichText))
        .evaluate()) {
      final s = (e.widget as RichText).text.toPlainText().trim();
      if (s.isEmpty) continue;
      if (s.runes.every((r) => r >= 0xE000 && r <= 0xF8FF)) continue; // icon font
      out.add(s);
    }
    for (final e in find
        .descendant(of: find.byKey(rootKey), matching: find.byType(EditableText))
        .evaluate()) {
      out.add((e.widget as EditableText).controller.text);
    }
    return out;
  }
}

double colorDistance(Color a, Color b) {
  final dr = (a.r - b.r) * 255, dg = (a.g - b.g) * 255, db = (a.b - b.b) * 255;
  return sqrt(dr * dr + dg * dg + db * db);
}

/// Pumps the L0 class. [lengths]: clip lengths in seconds; default Ari's
/// placeholder lengths for [lang]. Pass `manual: true` to end clips by hand.
Future<L0Harness> pumpL0(
  WidgetTester tester, {
  Size size = phone,
  String lang = 'en',
  AgeBand band = AgeBand.toddler,
  int seed = 1,
  bool manual = false,
  Map<String, double>? lengths,
  ProgressDoc? initial,
  RecordingStore? store,
  DateTime? start,
}) async {
  final h = L0Harness._(tester, size, lang, band);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);

  h.clock = FakeClock(start ?? DateTime(2026, 12, 4, 10));
  h.store = store ?? RecordingStore(initial);
  h.store.now = () => h.elapsed;
  final repo = LessonRepository(l0Assets);
  h.progress = ProgressService(h.store, h.clock, lessons: repo, random: Random(seed));
  h.clips = FakeClipOut(
      now: () => h.elapsed,
      stepNow: () => h.step,
      lengths: manual ? null : (lengths ?? placeholderSeconds[lang]!));
  h.lesson = await L0Lesson.load(l0Assets);

  await tester.pumpWidget(WidgetsApp(
    color: const Color(0xFFFFFFFF),
    pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
        PageRouteBuilder<T>(
            settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: RepaintBoundary(
      key: rootKey,
      child: L0ClassScreen(
        lesson: h.lesson,
        progress: h.progress,
        clips: h.clips,
        lang: lang,
        band: band,
        clock: h.clock,
        random: Random(seed),
        onHome: () => h.homeAt.add(h.elapsed),
      ),
    ),
  ));
  h._noteStep();
  return h;
}

// ---------------------------------------------------------------------------
// Touch targets from the semantics tree (the touch area, not the drawing; LIO-41)
// ---------------------------------------------------------------------------
class Target {
  Target(this.rect, this.label);
  final Rect rect;
  final String label;
  @override
  String toString() => '"$label" $rect';
}

List<Target> tapTargets(WidgetTester tester) {
  final owner = tester.binding.renderViews.first.owner?.semanticsOwner;
  expect(owner, isNotNull, reason: 'semantics must be on (tester.ensureSemantics)');
  final out = <Target>[];
  void visit(SemanticsNode n, Matrix4 parent) {
    final m = n.transform == null ? parent : (parent.clone()..multiply(n.transform!));
    final d = n.getSemanticsData();
    if (!d.flagsCollection.isHidden &&
        (d.hasAction(SemanticsAction.tap) || d.hasAction(SemanticsAction.longPress))) {
      out.add(Target(MatrixUtils.transformRect(m, n.rect), d.label));
    }
    n.visitChildren((c) {
      visit(c, m);
      return true;
    });
  }

  visit(owner!.rootSemanticsNode!, Matrix4.identity());
  return out;
}

double shortSide(Rect r) => min(r.width, r.height);

double edgeGap(Rect a, Rect b) {
  final dx = max(0.0, max(b.left - a.right, a.left - b.right));
  final dy = max(0.0, max(b.top - a.bottom, a.top - b.bottom));
  return sqrt(dx * dx + dy * dy);
}

double bandMin(AgeBand b) => switch (b) {
      AgeBand.toddler => 112.0,
      AgeBand.preschool => 88.0,
      AgeBand.early => 64.0,
    };
