import 'package:flutter/widgets.dart';

import 'app.dart';
import 'dev/dev_setup_stub.dart';

/// Internal test builds only (`liora-internal-<version>-<sha>.apk`, test
/// keystore, never uploaded to a store). The stub stands in for the parent
/// account and the voice pack (phase 2) so testers reach every phase 1
/// screen. `tool/check_no_dev_stub.sh` checks it is not in `main.dart` builds.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await immersive();
  runApp(await buildApp(accountSetup: const DevSetupStub(), voicePacks: const DevSetupStub()));
}
