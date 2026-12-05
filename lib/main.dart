import 'package:flutter/widgets.dart';

import 'app.dart';
import 'flow/flow.dart';

/// The store build (phase 1): no account backend, so Welcome stops on its
/// offline state (`UnavailableAccountSetup`). Internal test builds use
/// `main_dev.dart` instead (ADR-003 §2).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await immersive();
  runApp(await buildApp(
    accountSetup: const UnavailableAccountSetup(),
    voicePacks: const _NoVoicePacks(),
  ));
}

/// Screen 4 is phase 2; the clips ship inside the app for now.
class _NoVoicePacks implements VoicePackInstaller {
  const _NoVoicePacks();
  @override
  Future<SetupResult> install(String lang) async => SetupResult.unavailable();
}
