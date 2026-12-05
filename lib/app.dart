import 'dart:io';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'audio/audio.dart';
import 'engine/engine.dart';
import 'progress/progress.dart';
import 'ui/temp_home.dart';

const supportedLanguages = ['pt-BR', 'en', 'ja'];

/// Until a parent picks one, follow the phone's language when we have it.
String languageForDevice() {
  for (final l in PlatformDispatcher.instance.locales) {
    if (l.languageCode == 'pt') return 'pt-BR';
    if (l.languageCode == 'ja') return 'ja';
    if (l.languageCode == 'en') return 'en';
  }
  return 'en';
}

/// Wires everything together by constructor injection (ADR-001 §1).
Future<Widget> buildApp() async {
  final lessons = LessonRepository(rootBundle.loadString);
  final dir = await getApplicationDocumentsDirectory();
  final progress = ProgressService(
    JsonFileProgressStore(File('${dir.path}/progress.json')),
    const SystemClock(),
    lessons: lessons,
    random: Random(),
    defaultLanguage: languageForDevice(),
  );
  final voice = JustAudioVoiceOut(rootBundle.loadString);
  try {
    await JustAudioVoiceOut.configureSession();
  } catch (e) {
    debugPrint('audio session: $e');
  }
  await voice.setLanguage(await progress.language());
  return LioraApp(lessons: lessons, progress: progress, voice: voice, clips: JustAudioClipOut());
}

class LioraApp extends StatelessWidget {
  const LioraApp(
      {super.key, required this.lessons, required this.progress, required this.voice, required this.clips});
  final LessonRepository lessons;
  final ProgressService progress;
  final JustAudioVoiceOut voice;
  final ClipOut clips;

  @override
  Widget build(BuildContext context) => WidgetsApp(
        title: 'Liora',
        color: const Color(0xFFFFF8EC),
        debugShowCheckedModeBanner: false,
        textStyle: const TextStyle(color: Color(0xFF263238)),
        pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        // Temporary plain home until Teo's v6 child home (LIO-59) replaces it.
        home: TempHome(
          lessons: lessons,
          progress: progress,
          voice: voice,
          clips: clips,
          onLanguageChanged: voice.setLanguage,
        ),
      );
}
