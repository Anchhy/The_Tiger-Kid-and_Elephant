import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/khmer.dart';
import 'screens/home_screen.dart';
import 'services/level_progress.dart';
import 'ui/game_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(TigerKidElephantApp(progress: LevelProgress.local()));
}

class TigerKidElephantApp extends StatelessWidget {
  const TigerKidElephantApp({super.key, required this.progress});

  final LevelProgress progress;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: gameTitleKm,
      locale: khmerLocale,
      supportedLocales: const [khmerLocale],
      localizationsDelegates: khmerLocalizationDelegates,
      debugShowCheckedModeBanner: false,
      theme: gameTheme(),
      home: HomeScreen(progress: progress),
    );
  }
}
