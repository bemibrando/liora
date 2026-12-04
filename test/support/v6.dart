// Shared helpers for the v6 screens outside the class (LIO-65).
// Sources: board-approved preview v6 (LIO-17, sha256 c1f68d06…be2eaf),
// handoff-spec-v6, ADR-003 rev 2 (LIO-61) with the CTO's final table
// (design-review, LIO-64), and screens-v6-content (LIO-62).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'liora_v6.dart';

// ---------------------------------------------------------------------------
// Fixed numbers from the spec. Never read from tokens.css (LIO-41): a token
// change must not lower the bar.
// ---------------------------------------------------------------------------
const tapToddler = 112.0;
const tapPreschool = 88.0;
const tapEarly = 64.0;
const parentTarget = 48.0;
const parentIconSize = 40.0;
const minGap = 24.0;
const pickerGap = 28.0;
const roundChildButtonFloor = 72.0;

double bandMin(AgeBand b) => switch (b) {
      AgeBand.toddler => tapToddler,
      AgeBand.preschool => tapPreschool,
      AgeBand.early => tapEarly,
    };

/// Screen sizes from LIO-41 (dp): phone portrait and tablet landscape.
const v6Screens = <String, Size>{
  'phone 390x844': Size(390, 844),
  'tablet 1024x768': Size(1024, 768),
};
bool isTablet(Size s) => s.width > 600;

const v6Languages = ['pt-BR', 'en', 'ja'];

/// Key suffix used by `welcome-lang-<code>` / `addchild-lang-<code>` and the
/// clip ids `welcome.say.<id>` / text keys `lang.<id>`.
String langId(String code) => code == 'pt-BR' ? 'ptBR' : code;

/// "Today" for all v6 tests: 4 Dec 2026, 10:00 UTC.
final v6Now = DateTime.utc(2026, 12, 4, 10);

/// A real error type for simulated crashes, so tests can tell it apart.
class SimulatedCrash implements Exception {
  SimulatedCrash(this.where);
  final String where;
  @override
  String toString() => 'SimulatedCrash($where)';
}

// ---------------------------------------------------------------------------
// Store files: an in-memory folder that can "crash" at any write or delete.
// ---------------------------------------------------------------------------
enum FileOp { read, writeAtomic, delete, list }

class FakeStoreFiles implements StoreFiles {
  FakeStoreFiles([Map<String, List<int>>? initial]) {
    if (initial != null) files.addAll(initial);
  }

  final files = <String, List<int>>{};
  final log = <(FileOp, String)>[];

  /// Called before every operation. Return true to crash there.
  /// For writeAtomic, a crash leaves a partial `<name>.tmp` behind (as a
  /// real process killed mid-write would) and never changes `<name>`.
  bool Function(FileOp op, String name)? crashBefore;

  /// Crash right after a successful writeAtomic (the rename happened).
  bool Function(String name)? crashAfterWrite;

  void _maybeCrash(FileOp op, String name) {
    if (crashBefore?.call(op, name) ?? false) {
      crashBefore = null; // a process crashes once
      if (op == FileOp.writeAtomic) files['$name.tmp'] = utf8.encode('{"partial":');
      throw SimulatedCrash('$op $name');
    }
  }

  @override
  Future<List<int>?> read(String name) async {
    log.add((FileOp.read, name));
    _maybeCrash(FileOp.read, name);
    final b = files[name];
    return b == null ? null : List.of(b);
  }

  @override
  Future<void> writeAtomic(String name, List<int> bytes) async {
    log.add((FileOp.writeAtomic, name));
    _maybeCrash(FileOp.writeAtomic, name);
    files[name] = List.of(bytes);
    files.remove('$name.tmp');
    if (crashAfterWrite?.call(name) ?? false) {
      crashAfterWrite = null;
      throw SimulatedCrash('after writeAtomic $name');
    }
  }

  @override
  Future<void> delete(String name) async {
    log.add((FileOp.delete, name));
    _maybeCrash(FileOp.delete, name);
    files.remove(name);
  }

  @override
  Future<List<String>> list() async {
    log.add((FileOp.list, ''));
    _maybeCrash(FileOp.list, '');
    return files.keys.toList();
  }

  Map<String, dynamic> json(String name) =>
      jsonDecode(utf8.decode(files[name]!)) as Map<String, dynamic>;

  int writesTo(String name) =>
      log.where((e) => e.$1 == FileOp.writeAtomic && e.$2 == name).length;
}

const progressFile = 'progress.json';
const backupFile = 'progress.v1.bak.json';
const storeOwnedFiles = [
  'progress.json',
  'progress.json.tmp',
  'progress.v1.bak.json',
  'progress.v1.bak.json.tmp',
];

List<int> encodeJson(Map<String, dynamic> j) => utf8.encode(jsonEncode(j));

JsonFileProfileStore openStore(FakeStoreFiles files,
        {DateTime? now, int seed = 1}) =>
    JsonFileProfileStore(files,
        clock: FakeClock(now ?? v6Now), random: Random(seed));

/// Runs [action] and swallows a [SimulatedCrash] (the "process" died).
Future<void> crashes(Future<void> Function() action) async {
  try {
    await action();
  } on SimulatedCrash {
    // expected
  }
}

// ---------------------------------------------------------------------------
// Fixtures: a schema v1 file (today's app) and schema v2 files (ADR-003 §1).
// ---------------------------------------------------------------------------
const v1EventIds = [
  'a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1',
  'b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2',
  'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3',
];
const v1DeviceId = 'deadbeefdeadbeefdeadbeefdeadbeef';

Map<String, dynamic> v1Doc({String language = 'pt-BR'}) => {
      'schemaVersion': 1,
      'deviceId': v1DeviceId,
      'settings': {'language': language, 'v1OnlySetting': 'keep-me'},
      'topLevelUnknown': {'nested': [1, 2, 3]},
      'profiles': {
        'default': {
          'lessons': {
            'L1': {
              'setup': {'color1': 'red', 'shape1': 'circle'},
              'setupSeed': 7,
              'sessionsCompleted': 2,
            },
            'L2': {
              'setup': {'color1': 'blue', 'shape1': 'square'},
              'setupSeed': 9,
              'sessionsCompleted': 1,
              'futureLessonField': 'x',
            },
          },
          'events': [
            {'id': v1EventIds[0], 'type': 'sessionCompleted', 'lessonId': 'L1', 'at': '2026-11-29T09:00:00.000Z'},
            {'id': v1EventIds[1], 'type': 'sessionCompleted', 'lessonId': 'L1', 'at': '2026-11-30T09:00:00.000Z'},
            {'id': v1EventIds[2], 'type': 'sessionCompleted', 'lessonId': 'L2', 'at': '2026-12-01T09:00:00.000Z'},
            // An old event without an id: migration gives it one, once.
            {'type': 'sessionCompleted', 'lessonId': 'L2', 'at': '2026-12-01T09:30:00.000Z', 'marker': 'no-id-event'},
          ],
          'profileUnknown': 'keep-me-too',
        },
      },
    };

/// One child in a schema v2 file. Field names from ADR-003 §1.
class Kid {
  const Kid(this.id, this.animal, this.birthday,
      {this.nickname, this.playLanguage = 'en', this.events = const []});
  final String id;
  final String animal;
  final DateTime birthday;
  final String? nickname;
  final String playLanguage;
  final List<Map<String, dynamic>> events;
}

/// A completed class (ADR-003 §4: rest and stickers derive from it).
Map<String, dynamic> classCompleted(String id, DateTime at, {String lessonId = 'L0'}) =>
    {'id': id, 'type': 'classCompleted', 'lessonId': lessonId, 'at': at.toUtc().toIso8601String()};

Map<String, dynamic> v2Doc(List<Kid> kids,
        {String parentLanguage = 'en',
        bool accountDone = true,
        double sfx = 0.8,
        double music = 0.5}) =>
    {
      'schemaVersion': 2,
      'deviceId': '0123456789abcdef0123456789abcdef',
      'settings': {
        'parentLanguage': parentLanguage,
        'sfxVolume': sfx,
        'musicVolume': music,
        'setup': {
          'accountDone': accountDone,
          'voicePacks': {for (final l in v6Languages) l: true},
        },
      },
      'profileOrder': [for (final k in kids) k.id],
      'profiles': {
        for (final k in kids)
          k.id: {
            'id': k.id,
            'createdAt': '2026-12-01T00:00:00.000Z',
            'updatedAt': '2026-12-01T00:00:00.000Z',
            'rev': 1,
            'animal': k.animal,
            if (k.nickname != null) 'nickname': k.nickname,
            'birthday': {'y': k.birthday.year, 'm': k.birthday.month, 'd': k.birthday.day},
            'playLanguage': k.playLanguage,
            'startLesson': 'L0',
            'lessons': <String, dynamic>{},
            'events': k.events,
          },
      },
    };

/// Birthdays that give each band on [v6Now] (4 Dec 2026).
final toddlerBirthday = DateTime(2024, 3, 14); // 2 y 8 m
final preschoolBirthday = DateTime(2022, 8, 2); // 4 y 4 m
final earlyBirthday = DateTime(2020, 1, 21); // 6 y 10 m

DateTime birthdayFor(AgeBand b) => switch (b) {
      AgeBand.toddler => toddlerBirthday,
      AgeBand.preschool => preschoolBirthday,
      AgeBand.early => earlyBirthday,
    };

const animals = ['cat', 'bear', 'rabbit', 'frog', 'fox', 'owl'];

List<Kid> kidsOf(int n, {AgeBand band = AgeBand.early, String playLanguage = 'en'}) => [
      for (var i = 0; i < n; i++)
        Kid('kid$i', animals[i % animals.length], birthdayFor(band),
            nickname: 'Kid $i', playLanguage: playLanguage),
    ];

// ---------------------------------------------------------------------------
// Text: assets/i18n/<lang>/{voice,gate,screens}.json (LIO-62).
// ---------------------------------------------------------------------------
const v6TextFiles = ['voice.json', 'gate.json', 'screens.json'];

Map<String, String> readTextFile(String lang, String file) =>
    (jsonDecode(File('assets/i18n/$lang/$file').readAsStringSync()) as Map)
        .map((k, v) => MapEntry(k as String, v as String));

/// Every v6 key of one language (voice, gate and screens merged).
Map<String, String> v6Strings(String lang) => {
      for (final f in v6TextFiles) ...readTextFile(lang, f),
    };

String fill(String template, Map<String, Object> values) {
  var s = template;
  values.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// A RegExp that matches [template] with the given values filled in and any
/// placeholder not in [values] matching any text.
RegExp templatePattern(String template, Map<String, Object> values) {
  final parts = template.split(RegExp(r'(\{[A-Za-z]+\})'));
  final ph = RegExp(r'\{([A-Za-z]+)\}').allMatches(template).map((m) => m.group(1)!).toList();
  final b = StringBuffer('^');
  for (var i = 0; i < parts.length; i++) {
    b.write(RegExp.escape(parts[i]));
    if (i < ph.length) {
      final v = values[ph[i]];
      b.write(v == null ? '.+' : RegExp.escape('$v'));
    }
  }
  return RegExp('${b.toString()}\$', dotAll: true);
}

Set<String> placeholdersOf(String s) =>
    {for (final m in RegExp(r'\{([A-Za-z]+)\}').allMatches(s)) m.group(1)!};

// ---------------------------------------------------------------------------
// Voice: records clip ids. A clip "plays" until the test finishes it.
// ---------------------------------------------------------------------------
class PlayedClip {
  PlayedClip(this.id, this.lang);
  final String id;
  final String lang;
  @override
  String toString() => '$id($lang)';
}

class FakeClipOut implements ClipOut {
  final played = <PlayedClip>[];
  final _pending = <Completer<void>>[];
  int overlaps = 0;

  List<String> get ids => [for (final c in played) c.id];
  bool get isPlaying => _pending.isNotEmpty;

  @override
  Future<void> play(String clipId, {required String lang}) {
    if (_pending.isNotEmpty) overlaps++;
    played.add(PlayedClip(clipId, lang));
    final c = Completer<void>();
    _pending.add(c);
    return c.future;
  }

  void finishAll() {
    final all = List.of(_pending);
    _pending.clear();
    for (final c in all) {
      c.complete();
    }
  }

  @override
  Future<void> stop() async => finishAll();
}

class CountingAccountSetup implements AccountSetup {
  CountingAccountSetup(this.result);
  final SetupResult Function() result;
  int calls = 0;
  @override
  Future<SetupResult> start() async {
    calls++;
    return result();
  }
}

class CountingVoicePacks implements VoicePackInstaller {
  final installed = <String>[];
  @override
  Future<SetupResult> install(String lang) async {
    installed.add(lang);
    return SetupResult.ok(via: 'test');
  }
}

/// A stand-in for the class (LIO-48): shows which child it was opened for.
Widget fakeLesson(BuildContext context, String childId) =>
    SizedBox.expand(key: ValueKey('fake-lesson-$childId'));

Finder lessonFor(String childId) => find.byKey(ValueKey('fake-lesson-$childId'));
final anyLesson = find.byWidgetPredicate((w) =>
    w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('fake-lesson-'));

// ---------------------------------------------------------------------------
// Pumping the app root.
// ---------------------------------------------------------------------------
final _assets = preloadJsonAssets();

class Shell {
  Shell(this.files, this.store, this.clock, this.clips, this.account, this.packs);
  final FakeStoreFiles files;
  final JsonFileProfileStore store;
  final FakeClock clock;
  final FakeClipOut clips;
  final CountingAccountSetup account;
  final CountingVoicePacks packs;
}

void setScreen(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
}

Future<void> settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets every clip that is playing finish, and the screen react.
Future<void> quiet(WidgetTester tester, FakeClipOut clips) async {
  for (var i = 0; i < 20 && clips.isPlaying; i++) {
    clips.finishAll();
    await settle(tester, 3);
  }
}

Future<Shell> pumpShell(
  WidgetTester tester, {
  Map<String, dynamic>? doc,
  FakeStoreFiles? files,
  Size size = const Size(390, 844),
  DateTime? now,
  String deviceLanguage = 'en',
  AccountSetup? accountSetup,
  SetupResult Function()? accountResult,
}) async {
  setScreen(tester, size);
  addTearDown(tester.view.reset);
  final f = files ?? FakeStoreFiles({if (doc != null) progressFile: encodeJson(doc)});
  final clock = FakeClock(now ?? v6Now);
  final store = JsonFileProfileStore(f, clock: clock, random: Random(3));
  final clips = FakeClipOut();
  final account = CountingAccountSetup(accountResult ?? () => SetupResult.ok(via: 'test'));
  final packs = CountingVoicePacks();
  await tester.pumpWidget(LioraShell(
    store: store,
    clock: clock,
    accountSetup: accountSetup ?? account,
    voicePacks: packs,
    clips: clips,
    assets: mapReader(_assets),
    deviceLanguage: deviceLanguage,
    random: Random(5),
    lessonBuilder: fakeLesson,
  ));
  await settle(tester);
  return Shell(f, store, clock, clips, account, packs);
}

/// Disposes the app so no timer is left running.
Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> hold(WidgetTester tester, Finder f, Duration d) async {
  final g = await tester.startGesture(tester.getCenter(f));
  var left = d;
  while (left > Duration.zero) {
    final step = left > const Duration(milliseconds: 100) ? const Duration(milliseconds: 100) : left;
    await tester.pump(step);
    left -= step;
  }
  await g.up();
  await settle(tester);
}

/// Every number the gate can show, by its words in [lang].
Map<String, int> gateNumbersByWords(String lang) {
  final s = readTextFile(lang, 'gate.json');
  final out = <String, int>{};
  for (var n = 21; n <= 99; n++) {
    if (n % 10 == 0) continue;
    out[fill(s['gate.join']!, {'tens': s['gate.tens.${n ~/ 10}']!, 'unit': s['gate.units.${n % 10}']!})] = n;
  }
  return out;
}

/// The number shown on the gate right now, read from the words on screen.
int gateNumberOnScreen(WidgetTester tester, String lang) {
  final byWords = gateNumbersByWords(lang);
  final found = <int>{
    for (final t in allTexts(tester))
      if (byWords.containsKey(t.trim())) byWords[t.trim()]!,
  };
  expect(found, hasLength(1), reason: 'exactly one number in words on the gate');
  return found.single;
}

Future<void> typeOnGate(WidgetTester tester, int n) async {
  for (final d in '$n'.split('')) {
    await tester.tap(find.byKey(Key('gate-key-$d')));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await settle(tester);
}

/// Holds ⚙ for 2 s, then answers the gate. Ends on the parent area.
Future<void> openParentArea(WidgetTester tester, Shell s, {String lang = 'en'}) async {
  await quiet(tester, s.clips);
  await hold(tester, find.byKey(const Key('parent-icon')), const Duration(milliseconds: 2300));
  await quiet(tester, s.clips);
  await typeOnGate(tester, gateNumberOnScreen(tester, lang));
  await quiet(tester, s.clips);
  expect(find.byKey(const Key('pa-tab-profiles')), findsOneWidget);
}

// ---------------------------------------------------------------------------
// What is on screen.
// ---------------------------------------------------------------------------
/// The plain text of every RichText (Text builds one) and EditableText.
List<String> allTexts(WidgetTester tester, [Finder? within]) {
  final rich = within == null
      ? find.byType(RichText)
      : find.descendant(of: within, matching: find.byType(RichText));
  final edit = within == null
      ? find.byType(EditableText)
      : find.descendant(of: within, matching: find.byType(EditableText));
  return [
    for (final e in rich.evaluate()) (e.widget as RichText).text.toPlainText(),
    for (final e in edit.evaluate()) (e.widget as EditableText).controller.text,
  ];
}

bool anyTextMatches(WidgetTester tester, RegExp p) =>
    allTexts(tester).any((t) => p.hasMatch(t.trim()));

bool anyTextEquals(WidgetTester tester, String s) =>
    allTexts(tester).any((t) => t.trim() == s.trim());

/// Text widgets that are not inside any of [allowedRoots].
List<String> textsOutside(WidgetTester tester, List<Finder> allowedRoots) {
  final allowed = <Element>{
    for (final r in allowedRoots)
      for (final e in find.descendant(of: r, matching: find.byType(RichText)).evaluate()) e,
  };
  return [
    for (final e in find.byType(RichText).evaluate())
      if (!allowed.contains(e) && (e.widget as RichText).text.toPlainText().trim().isNotEmpty)
        (e.widget as RichText).text.toPlainText(),
    for (final e in find.byType(EditableText).evaluate()) (e.widget as EditableText).controller.text,
  ];
}

Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(Key(key)));

Finder keyPrefix(String prefix) => find.byWidgetPredicate((w) {
      final k = w.key;
      return k is ValueKey<String> && k.value.startsWith(prefix);
    });

List<String> keysWithPrefix(String prefix) => [
      for (final e in keyPrefix(prefix).evaluate()) (e.widget.key! as ValueKey<String>).value,
    ];

// ---------------------------------------------------------------------------
// Touch targets from the semantics tree (the touch area, not the drawing).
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
  expect(owner, isNotNull, reason: 'semantics are on by default in testWidgets');
  final out = <Target>[];
  void visit(SemanticsNode n, Matrix4 parent) {
    final m = n.transform == null ? parent : (parent.clone()..multiply(n.transform!));
    final d = n.getSemanticsData();
    if (!d.flagsCollection.isHidden &&
        (d.hasAction(SemanticsAction.tap) || d.hasAction(SemanticsAction.longPress) ||
            d.hasAction(SemanticsAction.increase))) {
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

/// Distance between the edges of two rectangles (0 when they touch or overlap).
double edgeGap(Rect a, Rect b) {
  final dx = max(0.0, max(b.left - a.right, a.left - b.right));
  final dy = max(0.0, max(b.top - a.bottom, a.top - b.bottom));
  return sqrt(dx * dx + dy * dy);
}

bool sameRect(Rect a, Rect b, {double eps = 1.0}) =>
    (a.left - b.left).abs() <= eps &&
    (a.top - b.top).abs() <= eps &&
    (a.right - b.right).abs() <= eps &&
    (a.bottom - b.bottom).abs() <= eps;

/// LIO-41 rules 1, 2 and 4 on one child screen.
/// [sameAction] lists keys of targets that do the same thing and may overlap
/// (home: the Start card, the play button inside it and the animal leaning
/// over its edge all start the class).
///
/// [viewport]: the scrolling area of a screen that scrolls (phone picker with
/// 4–10 children). A target cut by its edge shows only its visible part in
/// the semantics tree, so it is left out of the size rule here; the caller
/// must measure it whole after scrolling it into view.
void expectChildTargets(WidgetTester tester, AgeBand band,
    {List<String> sameAction = const [], String where = '', Rect? viewport}) {
  final min = bandMin(band);
  final icon = find.byKey(const Key('parent-icon'));
  expect(icon, findsOneWidget, reason: '$where: the parent icon is on every child screen');
  final iconRect = tester.getRect(icon);
  expect(iconRect.width, moreOrLessEquals(parentIconSize, epsilon: 0.5), reason: '$where ⚙ width');
  expect(iconRect.height, moreOrLessEquals(parentIconSize, epsilon: 0.5), reason: '$where ⚙ height');

  final groupRects = [for (final k in sameAction) if (find.byKey(Key(k)).evaluate().isNotEmpty) rectOf(tester, k)];
  bool inGroup(Rect r) => groupRects.any((g) => sameRect(g, r) || g.overlaps(r.deflate(1)));

  final targets = tapTargets(tester);
  expect(targets, isNotEmpty, reason: where);
  bool cutByViewport(Rect r) =>
      viewport != null &&
      ((r.top - viewport.top).abs() < 0.5 ||
          (r.bottom - viewport.bottom).abs() < 0.5 ||
          (r.left - viewport.left).abs() < 0.5 ||
          (r.right - viewport.right).abs() < 0.5);
  final small = <Target>[];
  for (final t in targets) {
    final isIcon = sameRect(t.rect, iconRect, eps: 2);
    if (!isIcon && shortSide(t.rect) < min - 0.01 && !cutByViewport(t.rect)) small.add(t);
  }
  expect(small, isEmpty,
      reason: '$where: every child target is at least $min (band $band); '
          'only the ⚙ (40) may be smaller. Too small: $small');

  for (var i = 0; i < targets.length; i++) {
    for (var j = i + 1; j < targets.length; j++) {
      final a = targets[i].rect, b = targets[j].rect;
      if (inGroup(a) && inGroup(b)) continue;
      if (a.contains(b.center) && sameRect(a, b, eps: 2)) continue; // one control, two nodes
      expect(edgeGap(a, b), greaterThanOrEqualTo(minGap - 0.01),
          reason: '$where: at least $minGap between ${targets[i]} and ${targets[j]}');
    }
  }
}

/// Every target at least 48 (parent area, setup screens, gate).
void expectGrownUpTargets(WidgetTester tester, {String where = ''}) {
  final targets = tapTargets(tester);
  expect(targets, isNotEmpty, reason: where);
  final small = [for (final t in targets) if (shortSide(t.rect) < parentTarget - 0.01) t];
  expect(small, isEmpty, reason: '$where: grown-up targets are at least $parentTarget. Too small: $small');
}

Future<T> withReduceMotion<T>(WidgetTester tester, Future<T> Function() body) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  try {
    return await body();
  } finally {
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
  }
}
