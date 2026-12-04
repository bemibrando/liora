import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liora/dev/dev_setup_stub.dart';

import '../support/liora_v6.dart';
import '../support/v6.dart';

/// Screen 1 · Welcome and language, with the offline state (preview v6
/// notes "welcome"; ADR-003 rev 2 §2). Phase 1 store builds stop on the
/// offline state (`UnavailableAccountSetup`); internal builds use the stub.
void main() {
  final strings = {for (final l in v6Languages) l: v6Strings(l)};

  Future<void> chooseLanguage(WidgetTester tester, Shell s, String code) async {
    await quiet(tester, s.clips);
    await tester.tap(find.byKey(Key('welcome-lang-$code')));
    await settle(tester);
    await quiet(tester, s.clips);
  }

  group('first start', () {
    for (final device in v6Languages) {
      testWidgets('device language $device: Welcome opens and says welcome.intro in it',
          (tester) async {
        final s = await pumpShell(tester, deviceLanguage: device);
        expect(find.byKey(const Key('welcome-lang-pt-BR')), findsOneWidget);
        expect(find.byKey(const Key('welcome-lang-en')), findsOneWidget);
        expect(find.byKey(const Key('welcome-lang-ja')), findsOneWidget);
        expect(s.clips.played, isNotEmpty);
        expect(s.clips.played.first.id, 'welcome.intro');
        expect(s.clips.played.first.lang, device);
        await unmount(tester);
      });
    }

    testWidgets('each language button is written in its own language and says its own '
        'welcome line', (tester) async {
      final s = await pumpShell(tester, deviceLanguage: 'en',
          accountResult: () => SetupResult.unavailable());
      for (final code in v6Languages) {
        final pill = find.byKey(Key('welcome-lang-$code'));
        final label = strings['en']!['lang.${langId(code)}']!;
        expect(allTexts(tester, pill).any((t) => t.contains(label)), isTrue,
            reason: '$code pill shows "$label"');
        for (final l in v6Languages) {
          expect(strings[l]!['lang.${langId(code)}'], label,
              reason: 'a language name is the same in every language file');
        }
      }
      await chooseLanguage(tester, s, 'ja');
      expect(s.clips.ids, contains('welcome.say.ja'));
      await unmount(tester);
    });

    testWidgets('choosing a language saves it as the parent-area language', (tester) async {
      final s = await pumpShell(tester, deviceLanguage: 'en',
          accountResult: () => SetupResult.unavailable());
      await chooseLanguage(tester, s, 'pt-BR');
      expect(s.files.json(progressFile)['settings']['parentLanguage'], 'pt-BR');
      await unmount(tester);
    });
  });

  group('offline state (phase 1 store build)', () {
    testWidgets('setup unavailable: the offline state in the chosen language, '
        'with one "Try again" and the offline line', (tester) async {
      final s = await pumpShell(tester, accountResult: () => SetupResult.unavailable());
      await chooseLanguage(tester, s, 'pt-BR');
      expect(s.account.calls, 1);
      expect(find.byKey(const Key('welcome-try-again')), findsOneWidget);
      expect(anyTextEquals(tester, strings['pt-BR']!['offline.title']!), isTrue);
      expect(s.clips.ids, contains('welcome.offline'));
      expect(find.byKey(const Key('addchild-save')), findsNothing);
      await unmount(tester);
    });

    testWidgets('nothing is timed: 10 minutes later it has not retried by itself',
        (tester) async {
      final s = await pumpShell(tester, accountResult: () => SetupResult.unavailable());
      await chooseLanguage(tester, s, 'en');
      final calls = s.account.calls;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(minutes: 1));
      }
      expect(s.account.calls, calls);
      expect(find.byKey(const Key('welcome-try-again')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('"Try again" calls setup again; when it works, Add child opens',
        (tester) async {
      var online = false;
      final s = await pumpShell(tester,
          accountResult: () => online ? SetupResult.ok(via: 'test') : SetupResult.unavailable());
      await chooseLanguage(tester, s, 'en');
      expect(find.byKey(const Key('welcome-try-again')), findsOneWidget);
      online = true;
      await tester.tap(find.byKey(const Key('welcome-try-again')));
      await settle(tester);
      await quiet(tester, s.clips);
      expect(s.account.calls, 2);
      expect(find.byKey(const Key('addchild-save')), findsOneWidget);
      expect(s.files.json(progressFile)['settings']['setup']['accountDone'], isTrue);
      await unmount(tester);
    });

    testWidgets('the store build binding (UnavailableAccountSetup) stops on the offline state',
        (tester) async {
      final s = await pumpShell(tester, accountSetup: const UnavailableAccountSetup());
      await chooseLanguage(tester, s, 'en');
      expect(find.byKey(const Key('welcome-try-again')), findsOneWidget);
      expect(find.byKey(const Key('addchild-save')), findsNothing);
      await unmount(tester);
    });
  });

  testWidgets('(b) the dev stub marker is used at runtime: saved as setup.accountVia',
      (tester) async {
    expect(devStubMarker, 'LIORA_DEV_STUB');
    final r = await const DevSetupStub().start();
    expect(r.ok, isTrue);
    expect(r.via, devStubMarker);

    final s = await pumpShell(tester, accountSetup: const DevSetupStub());
    await chooseLanguage(tester, s, 'en');
    expect(s.files.json(progressFile)['settings']['setup']['accountVia'], devStubMarker);
    await unmount(tester);
  });

  testWidgets('setup not finished: Welcome again on the next start, never the child screens',
      (tester) async {
    final s = await pumpShell(tester, doc: v2Doc(kidsOf(2), accountDone: false));
    expect(find.byKey(const Key('welcome-lang-en')), findsOneWidget);
    expect(keyPrefix('picker-child-'), findsNothing);
    expect(find.byKey(const Key('home-start-card')), findsNothing);
    await quiet(tester, s.clips);
    await unmount(tester);
  });

  for (final e in v6Screens.entries) {
    for (final lang in v6Languages) {
      testWidgets('${e.key}, $lang: every Welcome and offline target is at least 48',
          (tester) async {
        final s = await pumpShell(tester, size: e.value, deviceLanguage: lang,
            accountResult: () => SetupResult.unavailable());
        expectGrownUpTargets(tester, where: 'welcome');
        await chooseLanguage(tester, s, lang);
        expectGrownUpTargets(tester, where: 'offline');
        final pill = rectOf(tester, 'welcome-try-again');
        expect(pill.height, greaterThanOrEqualTo(60 - 0.5), reason: 'pill buttons are 60 tall');
        await unmount(tester);
      });
    }
  }
}
