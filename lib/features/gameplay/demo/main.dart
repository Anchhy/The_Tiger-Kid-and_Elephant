import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../gameplay.dart';

/// Standalone entry point for testing Kid movement without touching M5's
/// GameScreen:
///
///   flutter run -t lib/features/gameplay/demo/main.dart -d linux
///   flutter run -t lib/features/gameplay/demo/main.dart -d emulator-5554
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const KidMovementDemoApp());
}

class KidMovementDemoApp extends StatelessWidget {
  const KidMovementDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kid Movement Prototype',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: GameWidget(game: KidMovementDemoGame())),
    );
  }
}

class KidMovementDemoGame extends KidMovementGame {
  @override
  Future<void> onLoad() async {
    // Lower priority keeps the background behind the Kid even though the
    // Kid is added by the game base class.
    add(
      RectangleComponent(
        size: size,
        priority: -1,
        paint: Paint()..color = const Color(0xFF173A28),
      ),
    );
    add(
      TextComponent(
        text: 'WASD / arrows to walk · hold Shift to sprint · drag on touch',
        textRenderer: TextPaint(
          style: const TextStyle(fontSize: 16, color: Colors.white),
        ),
        priority: 2,
        anchor: Anchor.center,
        position: Vector2(size.x / 2, 28),
      ),
    );
    await super.onLoad();
  }
}
