import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/text.dart';
import 'package:material_ui/material_ui.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final FlameGame game;

  @override
  void initState() {
    super.initState();
    game = InitialGameScene();
  }

  @override
  void dispose() {
    game.pauseEngine();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: GameWidget(game: game)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: IconButton.filled(
                key: const Key('return-to-home'),
                tooltip: 'Return to Home',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InitialGameScene extends FlameGame {
  InitialGameScene();

  @override
  Future<void> onLoad() async {
    await super.onLoad(); 
    
    add(
      RectangleComponent(
        size: size,
        paint: Paint()..color = const Color(0xFF173A28),
      ),
    );

    add(
      TextComponent(
        text: 'The Tiger, Kid, and Elephant',
        textRenderer: TextPaint(
          style: const TextStyle(
            fontSize: 32,
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        anchor: Anchor.center,
        position: size / 2,
      ),
    );

    add(
      TextComponent(
        text: 'Initial Flame Game Scene',
        textRenderer: TextPaint(
          style: const TextStyle(fontSize: 20, color: Colors.white70),
        ),
        anchor: Anchor.center,
        position: Vector2(size.x / 2, size.y / 2 + 60),
      ),
    );
  }
}
