import 'dart:math';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'audio/audio.dart';
import 'engine/engine.dart';
import 'flow/flow.dart';
import 'profiles/profiles.dart';
import 'progress/progress.dart';
import 'screens/screens.dart';
import 'theme/fonts.dart';
import 'ui/ui.dart';

/// The phone's first language, as one of the three app languages.
String deviceLanguage() {
  final locales = PlatformDispatcher.instance.locales;
  return supportedLanguage(locales.isEmpty ? 'en' : locales.first.toLanguageTag());
}

/// Wires the app by constructor injection (ADR-001 §1, ADR-003 §2). The two
/// entry points differ only in [accountSetup] and [voicePacks]:
/// `main.dart` binds `UnavailableAccountSetup` (phase 1 store builds stop on
/// Welcome's offline state); `main_dev.dart` binds the dev stub.
Future<Widget> buildApp({required AccountSetup accountSetup, required VoicePackInstaller voicePacks}) async {
  LioraFonts.registerLicences();
  final dir = await getApplicationDocumentsDirectory();
  const clock = SystemClock();
  final store = JsonFileProfileStore(IoStoreFiles(dir), clock: clock, random: Random.secure());
  try {
    await JustAudioVoiceOut.configureSession();
  } catch (e) {
    debugPrint('audio session: $e');
  }
  final lessons = LessonRepository(rootBundle.loadString);
  final clips = JustAudioClipOut(sfxVolume: () async => (await store.settings()).sfxVolume);
  return LioraShell(
    store: store,
    clock: clock,
    accountSetup: accountSetup,
    voicePacks: voicePacks,
    clips: clips,
    assets: rootBundle.loadString,
    deviceLanguage: deviceLanguage(),
    random: Random.secure(),
    lessonBuilder: (context, childId) => ChildLesson(store: store, lessons: lessons, childId: childId),
  );
}

/// The class for one child, on that child's own progress (LIO-48 replaces
/// the lesson inside with Lesson 0).
class ChildLesson extends StatefulWidget {
  const ChildLesson({super.key, required this.store, required this.lessons, required this.childId});
  final ProfileStore store;
  final LessonRepository lessons;
  final String childId;

  @override
  State<ChildLesson> createState() => _ChildLessonState();
}

class _ChildLessonState extends State<ChildLesson> {
  late final ProgressService _progress = ProgressService(
    widget.store.progressFor(widget.childId),
    const SystemClock(),
    lessons: widget.lessons,
    random: Random(),
  );
  final JustAudioVoiceOut _voice = JustAudioVoiceOut(rootBundle.loadString);
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    await _voice.setLanguage(await _progress.language());
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _voice.stop();
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ready
      ? LessonScreen(lessons: widget.lessons, progress: _progress, voice: _voice)
      : const SizedBox.expand();
}

/// Full screen, so little fingers do not hit the system bars by accident.
Future<void> immersive() => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

