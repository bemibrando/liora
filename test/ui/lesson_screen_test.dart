import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/liora.dart';

final _assets = preloadJsonAssets();

class _Harness {
  _Harness(this.store, this.voice, this.progress);
  final InMemoryProgressStore store;
  final FakeVoiceOut voice;
  final ProgressService progress;

  List<PhraseRequest> get contentLines =>
      [for (final l in voice.lines) if (!isFixedLine(l)) l];
}

Future<_Harness> _pumpLesson(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  EdgeInsets padding = EdgeInsets.zero,
  ProgressDoc? initial,
}) async {
  _setScreen(tester, size, padding);
  addTearDown(tester.view.reset);
  final lessons = LessonRepository(mapReader(_assets));
  final store = InMemoryProgressStore(initial);
  final progress = ProgressService(store, FakeClock(),
      lessons: lessons, random: Random(4));
  final voice = FakeVoiceOut();
  // Plain WidgetsApp so the tests do not depend on a design library.
  await tester.pumpWidget(WidgetsApp(
    color: const Color(0xFFFFFFFF),
    pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
        PageRouteBuilder<T>(
            settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: LessonScreen(
        lessons: lessons, progress: progress, voice: voice, random: Random(9)),
  ));
  await _settle(tester);
  return _Harness(store, voice, progress);
}

void _setScreen(WidgetTester tester, Size size, EdgeInsets p) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  final fp = FakeViewPadding(left: p.left, top: p.top, right: p.right, bottom: p.bottom);
  tester.view.padding = fp;
  tester.view.viewPadding = fp;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets the voice finish every line that is playing right now.
Future<void> _quiet(WidgetTester tester, FakeVoiceOut voice) async {
  for (var i = 0; i < 50 && voice.isSpeaking; i++) {
    voice.finish();
    await _settle(tester);
  }
}

final _shapeFinder = find.byWidgetPredicate((w) =>
    w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('shape-'));

List<Rect> _shapeRects(WidgetTester tester) =>
    [for (final e in _shapeFinder.evaluate()) tester.getRect(find.byWidget(e.widget))];

/// Taps at varied places (corners, centre, on shapes) until [done].
Future<void> _playUntil(WidgetTester tester, _Harness h, bool Function() done,
    {void Function()? check}) async {
  for (var step = 0; step < 400; step++) {
    check?.call();
    if (done()) return;
    if (h.voice.isSpeaking) {
      h.voice.finish();
    } else {
      final size = tester.view.physicalSize;
      final shapes = _shapeRects(tester);
      final points = [
        const Offset(6, 6), // top-left corner, where the old LIO-7 hotspot was
        Offset(size.width - 6, size.height - 6),
        size.center(Offset.zero),
        Offset(size.width - 6, 6),
        Offset(6, size.height - 6),
        if (shapes.isNotEmpty) shapes.first.center, // tapping a shape counts too
      ];
      await tester.tapAt(points[step % points.length]);
    }
    await _settle(tester);
  }
  fail('lesson did not reach the expected point');
}

void main() {
  for (final entry in testScreens.entries) {
    testWidgets('${entry.key}: a whole session by tapping anywhere; shapes '
        'stay inside safe margins and never overlap, also after rotating',
        (tester) async {
      var (size, padding) = entry.value;
      final h = await _pumpLesson(tester, size: size, padding: padding);

      void check() {
        final rects = _shapeRects(tester);
        expect(anyOverlap(rects), isFalse);
        final safe = safeRect(size, padding);
        for (final r in rects) {
          expect(insideRect(r, safe, eps: 0.5), isTrue, reason: '$r outside $safe');
        }
      }

      // Round 1 done, then rotate.
      await _playUntil(tester, h, () => h.contentLines.length >= 5 && !h.voice.isSpeaking,
          check: check);
      (size, padding) = (size.flipped, EdgeInsets.fromLTRB(
          padding.top, padding.left, padding.bottom, padding.right));
      _setScreen(tester, size, padding);
      await _settle(tester);
      check();

      await _playUntil(tester, h, () => h.contentLines.length >= 11 && !h.voice.isSpeaking,
          check: check);
      await _quiet(tester, h.voice);
      await tester.pump(const Duration(seconds: 3));

      expect(h.contentLines.length, 11);
      expect(h.voice.overlaps, 0);
      final doc = (await h.store.load()).toJson();
      expect(doc['profiles']['default']['lessons']['L1']['sessionsCompleted'], 1);

      await tester.pumpWidget(const SizedBox()); // dispose: no timers left
    });
  }

  testWidgets('no timer ends a round: 10 idle minutes change nothing, '
      'then a tap still works', (tester) async {
    final h = await _pumpLesson(tester);
    // Reach round 1 with one shape on screen.
    await _playUntil(tester, h, () => h.contentLines.length >= 3 && !h.voice.isSpeaking);
    final shapesBefore = _shapeRects(tester).length;
    final contentBefore = h.contentLines.length;
    expect(shapesBefore, 1);

    for (var s = 0; s < 600; s++) {
      await tester.pump(const Duration(seconds: 1));
      if (h.voice.isSpeaking) h.voice.finish(); // gentle re-invites are fine
    }
    await _settle(tester);
    expect(_shapeRects(tester), hasLength(shapesBefore));
    expect(h.contentLines.length, contentBefore);
    expect(h.voice.lines.where((l) => !isFixedLine(l)), hasLength(contentBefore));
    expect(h.voice.overlaps, 0);

    await _quiet(tester, h.voice);
    await tester.tapAt(const Offset(180, 320));
    await _settle(tester);
    expect(_shapeRects(tester), hasLength(2));
    await tester.pumpWidget(const SizedBox());
  });

  // LIO-65 item 4: the LIO-7 gate (3 s hold on a hidden top-left hotspot,
  // then a reset menu) is replaced by the v6 gate (hold the 40 pt ⚙ for 2 s,
  // then a number in words; test/screens/gate_screen_test.dart). The two
  // LIO-11 tests of the old gate are retired; this one checks it is gone.
  // With no hotspot, the press-and-release in the corner reaches the lesson's
  // tap-anywhere handler and may count as one tap (LIO-97), so the lesson may
  // move on by a step. What must hold: no menu, no gate, and the lesson is not
  // paused (the next tap still moves it on).
  testWidgets('the old LIO-7 gate is gone: no hidden hotspot, no reset menu or gate after '
      'a 3 s hold in the corner, and the lesson is not paused', (tester) async {
    final h = await _pumpLesson(tester);
    await _playUntil(tester, h, () => h.contentLines.length >= 2 && !h.voice.isSpeaking);
    expect(find.byKey(const Key('parent-hotspot')), findsNothing);
    final g = await tester.startGesture(const Offset(6, 6));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 100));
    await g.up();
    await _settle(tester);
    expect(find.byKey(const Key('reset-progress')), findsNothing);
    expect(find.byKey(const Key('close-menu')), findsNothing, reason: 'no LIO-7 parent menu');
    expect(find.byKey(const Key('gate-key-0')), findsNothing, reason: 'no gate');

    await _quiet(tester, h.voice);
    final linesAfterHold = h.contentLines.length;
    await tester.tapAt(tester.view.physicalSize.center(Offset.zero));
    await _settle(tester);
    expect(h.contentLines.length, greaterThan(linesAfterHold),
        reason: 'the lesson is not paused: a tap still moves it on');
    await _quiet(tester, h.voice);
    await tester.pumpWidget(const SizedBox());
  });
}
