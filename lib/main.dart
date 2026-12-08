import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'ui/game_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(const TigerKidElephantApp());
}

class TigerKidElephantApp extends StatelessWidget {
  const TigerKidElephantApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'The Tiger, Kid, and Elephant',
      debugShowCheckedModeBanner: false,
      theme: gameTheme(),
      home: const HomeScreen(),
    );
  }
}
