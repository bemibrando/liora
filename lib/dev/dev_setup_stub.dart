// Internal test builds only (ADR-003 §2). Imported only by lib/main_dev.dart:
// nothing reachable from lib/main.dart may import this folder, and
// tool/check_no_dev_stub.sh checks that the marker is not in release builds.
import '../flow/flow.dart';

/// Saved as `settings.setup.accountVia`, so the stub is used at runtime and
/// tree shaking cannot drop the string from a build that contains the stub.
const devStubMarker = 'LIORA_DEV_STUB';

/// Pretends the parent account and the voice pack are done, so testers can
/// reach every phase 1 screen without the backend (phase 2).
class DevSetupStub implements AccountSetup, VoicePackInstaller {
  const DevSetupStub();

  @override
  Future<SetupResult> start() async => SetupResult.ok(via: devStubMarker);

  @override
  Future<SetupResult> install(String lang) async => SetupResult.ok(via: devStubMarker);
}
