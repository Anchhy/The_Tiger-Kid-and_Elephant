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

class KidMovementDemoGame extends KidMovementGame with LevelOutcomeEvents {
  late final Tiger tiger;
  late final ElephantGoal elephant;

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
    // Sample walls for trying collision by hand; real levels come from M1.
    walls = WallMap([
      WallRect(size.x * 0.22, size.y * 0.15, 32, size.y * 0.5),
      WallRect(size.x * 0.40, size.y * 0.74, size.x * 0.35, 32),
      WallRect(size.x * 0.68, size.y * 0.18, 120, 90),
    ]);
    for (final wall in walls.walls) {
      add(
        RectangleComponent(
          position: Vector2(wall.left, wall.top),
          size: Vector2(wall.width, wall.height),
          priority: -1,
          paint: Paint()..color = const Color(0xFF8D6E4A),
        ),
      );
    }
    add(
      TextComponent(
        text:
            'WASD / arrows to walk · Shift to sprint · '
            'reach the Elephant, avoid the Tiger',
        textRenderer: TextPaint(
          style: const TextStyle(fontSize: 16, color: Colors.white),
        ),
        priority: 2,
        anchor: Anchor.center,
        position: Vector2(size.x / 2, 28),
      ),
    );

    // Sample Tiger patrol and Elephant position; real values come from M1's
    // level data.
    tiger = Tiger(
      position: Vector2(size.x * 0.1, size.y * 0.2),
      walls: walls,
      brain: TigerBrain(
        patrolRoute: [
          (x: size.x * 0.1, y: size.y * 0.2),
          (x: size.x * 0.1, y: size.y * 0.85),
          (x: size.x * 0.3, y: size.y * 0.9),
        ],
      ),
    );
    elephant = ElephantGoal(
      position: Vector2(size.x * 0.9, size.y * 0.6),
      onReached: () => reportOutcome(LevelOutcome.elephantReached),
    );
    add(elephant);
    add(tiger);

    outcomes.listen((outcome) {
      kid?.enabled = false;
      tiger.enabled = false;
      add(
        TextComponent(
          text: switch (outcome) {
            LevelOutcome.elephantReached => 'You reached the Elephant!',
            LevelOutcome.tigerCaughtKid => 'The Tiger caught you!',
          },
          textRenderer: TextPaint(
            style: const TextStyle(fontSize: 32, color: Colors.white),
          ),
          priority: 3,
          anchor: Anchor.center,
          position: size / 2,
        ),
      );
    });

    await super.onLoad();
    // The Kid is created by the base class, so wire it up afterwards.
    tiger.target = kid;
    elephant.visitor = kid;
  }
}
