import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/khmer.dart';
import 'screens/home_screen.dart';
import 'services/game_audio.dart';
import 'services/level_progress.dart';
import 'ui/game_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(
    TigerKidElephantApp(
      progress: LevelProgress.local(),
      audio: GameAudio.local(),
    ),
  );
}

class TigerKidElephantApp extends StatefulWidget {
  const TigerKidElephantApp({super.key, required this.progress, this.audio});

  final LevelProgress progress;
  final GameAudio? audio;

  @override
  State<TigerKidElephantApp> createState() => _TigerKidElephantAppState();
}

class _TigerKidElephantAppState extends State<TigerKidElephantApp> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.audio?.initialize());
  }

  @override
  void didUpdateWidget(TigerKidElephantApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio) {
      oldWidget.audio?.dispose();
      unawaited(widget.audio?.initialize());
    }
  }

  @override
  void dispose() {
    widget.audio?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: gameTitleKm,
      locale: khmerLocale,
      supportedLocales: const [khmerLocale],
      localizationsDelegates: khmerLocalizationDelegates,
      debugShowCheckedModeBanner: false,
      theme: gameTheme(),
      home: HomeScreen(progress: widget.progress),
    );
    final audio = widget.audio;
    return audio == null ? app : AudioScope(audio: audio, child: app);
  }
}
