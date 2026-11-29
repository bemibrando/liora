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
        const Offset(6, 6), // top-left corner, where the parent hotspot lives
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

ProgressDoc _onL2() => ProgressDoc.fromJson({
      'schemaVersion': 1,
      'deviceId': '00000000000000000000000000000002',
      'settings': {'language': 'en'},
      'profiles': {
        'default': {
          'lessons': {
            'L1': {
              'setup': {'color1': 'red', 'shape1': 'circle'},
              'setupSeed': 1,
              'sessionsCompleted': 2,
            },
          },
          'events': <Object>[],
        },
      },
    });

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

  group('parental gate (hidden parent menu)', () {
    Future<void> hold(WidgetTester tester, Finder f, Duration d) async {
      final g = await tester.startGesture(tester.getCenter(f));
      await tester.pump(d);
      await tester.pump(const Duration(milliseconds: 100));
      await g.up();
      await _settle(tester);
    }

    testWidgets('a tap or a 1 s hold does not open the menu', (tester) async {
      final h = await _pumpLesson(tester);
      await _quiet(tester, h.voice);
      await tester.tap(find.byKey(const Key('parent-hotspot')));
      await _settle(tester);
      expect(find.byKey(const Key('reset-progress')), findsNothing);
      await hold(tester, find.byKey(const Key('parent-hotspot')),
          const Duration(seconds: 1));
      expect(find.byKey(const Key('reset-progress')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a 3 s hold opens it without advancing the lesson; holding '
        'reset returns progress to L1', (tester) async {
      final h = await _pumpLesson(tester, initial: _onL2());
      await _playUntil(tester, h, () => h.contentLines.length >= 2 && !h.voice.isSpeaking);
      // L2 differs from the saved L1 setup.
      expect(h.contentLines.first.color, isNot('red'));
      final linesBefore = h.contentLines.length;
      final shapesBefore = _shapeRects(tester).length;

      await hold(tester, find.byKey(const Key('parent-hotspot')),
          const Duration(seconds: 3));
      expect(find.byKey(const Key('reset-progress')), findsOneWidget);
      expect(h.contentLines.length, linesBefore);
      expect(_shapeRects(tester).length, shapesBefore);

      await hold(tester, find.byKey(const Key('reset-progress')),
          const Duration(seconds: 3));
      expect(await h.progress.currentLesson(), 'L1');
      final lessons = (await h.store.load()).toJson()['profiles']['default']['lessons'] as Map;
      expect((lessons['L1'] as Map?)?['sessionsCompleted'] ?? 0, 0);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
