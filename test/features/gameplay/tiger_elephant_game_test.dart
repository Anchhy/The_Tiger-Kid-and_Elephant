import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tiger_kid_elephant/features/gameplay/gameplay.dart';

/// Flame's Vector2 stores float32; compare positions to well below a pixel.
const double _tolerance = 0.01;

/// A game set up the way `docs/week2-integration.md` describes: the movement
/// game plus `LevelOutcomeEvents`.
class _LevelGame extends KidMovementGame with LevelOutcomeEvents {}

class _Scene {
  _Scene(this.game, this.kid);

  final _LevelGame game;
  final Kid kid;

  void advance({int frames = 1, double dt = 1 / 60}) {
    for (var i = 0; i < frames; i++) {
      game.update(dt);
    }
  }
}

/// Mounts a game with the Kid at [kidAt] plus the given Tiger and Elephant.
/// The test then drives it with exact `update(dt)` calls (no frame pumping).
Future<_Scene> _mount(
  WidgetTester tester, {
  required Vector2 kidAt,
  Tiger? tiger,
  ElephantGoal? elephant,
  WallMap? walls,
}) async {
  await tester.runAsync(() async {
    for (final image in [
      'characters/kid_idle_map.png',
      'characters/kid_walk_map.png',
      'characters/kid_run.png',
      'characters/tiger_walk_1.png',
      'characters/tiger_walk_2.png',
      'characters/tiger_walk_3.png',
      'characters/tiger_walk_4.png',
      'characters/elephant_hero.png',
    ]) {
      await Sprite.load(image);
    }
  });

  final game = _LevelGame();
  final kid = Kid(movement: game.movement, initialPosition: kidAt);
  game.attachKid(kid);
  if (walls != null) {
    game.walls = walls;
    tiger?.walls = walls;
  }
  if (tiger != null) {
    tiger.target = kid;
    game.add(tiger);
  }
  if (elephant != null) {
    elephant.visitor = kid;
    game.add(elephant);
  }

  await tester.pumpWidget(GameWidget(game: game));
  for (var i = 0; i < 5; i++) {
    final ready =
        kid.isMounted &&
        (tiger?.isMounted ?? true) &&
        (elephant?.isMounted ?? true);
    if (ready) break;
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(kid.isMounted, isTrue);
  return _Scene(game, kid);
}

void main() {
  group('Tiger component', () {
    testWidgets('loads the walk cycle at the configured height', (
      tester,
    ) async {
      final tiger = Tiger(position: Vector2(100, 100));
      await _mount(tester, kidAt: Vector2(700, 500), tiger: tiger);

      expect(tiger.isMounted, isTrue);
      expect(tiger.sprite, isNotNull);
      expect(tiger.size.y, closeTo(72, _tolerance));
    });

    testWidgets('chases the Kid when the Kid is in range', (tester) async {
      final tiger = Tiger(position: Vector2(250, 300));
      final scene = await _mount(
        tester,
        kidAt: Vector2(400, 300),
        tiger: tiger,
      );
      // Mounting pumps a few frames, so measure from where the Tiger is now.
      final startX = tiger.position.x;

      scene.advance(frames: 30);

      expect(tiger.state, TigerState.chasing);
      expect(
        tiger.position.x,
        closeTo(startX + const TigerConfig().chaseSpeed * 0.5, _tolerance),
      );
      expect(tiger.position.y, closeTo(300, _tolerance));
    });

    testWidgets('ignores the Kid when out of range', (tester) async {
      final tiger = Tiger(position: Vector2(100, 100));
      final scene = await _mount(
        tester,
        kidAt: Vector2(700, 500),
        tiger: tiger,
      );

      scene.advance(frames: 60);

      expect(tiger.state, TigerState.prowling);
      expect(tiger.position, Vector2(100, 100));
    });

    testWidgets('gives up when the Kid escapes, after the lose delay', (
      tester,
    ) async {
      final tiger = Tiger(position: Vector2(250, 300));
      final scene = await _mount(
        tester,
        kidAt: Vector2(400, 300),
        tiger: tiger,
      );
      scene.advance();
      expect(tiger.state, TigerState.chasing);

      // The Kid teleports far away (e.g. a level script); the Tiger keeps
      // searching briefly, then returns to prowling.
      scene.kid.position.setValues(780, 580);
      scene.advance(frames: 30);
      expect(tiger.state, TigerState.chasing);
      scene.advance(frames: 60);
      expect(tiger.state, TigerState.prowling);
    });

    testWidgets('does not walk through walls while chasing', (tester) async {
      final wall = WallMap(const [WallRect(300, 0, 20, 600)]);
      final tiger = Tiger(
        position: Vector2(200, 300),
        brain: TigerBrain(config: const TigerConfig(requireLineOfSight: false)),
      );
      final scene = await _mount(
        tester,
        kidAt: Vector2(380, 300),
        tiger: tiger,
        walls: wall,
      );

      for (var i = 0; i < 120; i++) {
        scene.advance();
        expect(
          wall.overlaps(
            tiger.position.x,
            tiger.position.y,
            tiger.collisionSize.x / 2,
            tiger.collisionSize.y / 2,
          ),
          isFalse,
        );
      }
      expect(
        tiger.position.x,
        closeTo(300 - tiger.collisionSize.x / 2, _tolerance),
      );
    });

    testWidgets('a wall between them hides the Kid from the Tiger', (
      tester,
    ) async {
      final wall = WallMap(const [WallRect(300, 0, 20, 600)]);
      final tiger = Tiger(position: Vector2(200, 300));
      final scene = await _mount(
        tester,
        kidAt: Vector2(380, 300),
        tiger: tiger,
        walls: wall,
      );

      scene.advance(frames: 60);
      expect(tiger.state, TigerState.prowling);
    });

    testWidgets('animates and faces the way it moves', (tester) async {
      final tiger = Tiger(position: Vector2(400, 300));
      final scene = await _mount(
        tester,
        kidAt: Vector2(250, 300),
        tiger: tiger,
      );
      final firstFrame = tiger.sprite;

      scene.advance(frames: 12);

      expect(tiger.sprite, isNot(same(firstFrame)));
      expect(tiger.isFlippedHorizontally, isTrue); // moving left
    });

    testWidgets('a disabled Tiger stays still', (tester) async {
      final tiger = Tiger(position: Vector2(250, 300))..enabled = false;
      final scene = await _mount(
        tester,
        kidAt: Vector2(400, 300),
        tiger: tiger,
      );

      scene.advance(frames: 60);
      expect(tiger.position, Vector2(250, 300));
    });
  });

  group('Elephant goal', () {
    testWidgets('nothing happens while the Kid is away from the Elephant', (
      tester,
    ) async {
      var reached = 0;
      final elephant = ElephantGoal(
        position: Vector2(700, 300),
        onReached: () => reached++,
      );
      final scene = await _mount(
        tester,
        kidAt: Vector2(200, 300),
        elephant: elephant,
      );

      scene.advance(frames: 120);

      expect(reached, 0);
      expect(elephant.reached, isFalse);
      expect(scene.game.outcome, isNull);
    });

    testWidgets('walking the Kid to the Elephant completes the level once', (
      tester,
    ) async {
      var reached = 0;
      late final _Scene scene;
      final elephant = ElephantGoal(
        position: Vector2(500, 300),
        onReached: () {
          reached++;
          scene.game.reportOutcome(LevelOutcome.elephantReached);
        },
      );
      scene = await _mount(
        tester,
        kidAt: Vector2(300, 300),
        elephant: elephant,
      );

      // Walk right (D) into the Elephant and keep walking for a while.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      scene.advance(frames: 180);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
      scene.advance(frames: 60);

      expect(reached, 1);
      expect(elephant.reached, isTrue);
      expect(scene.game.outcome, LevelOutcome.elephantReached);
      // The Kid walked through the goal and beyond: still only one event.
      expect(scene.kid.x, greaterThan(elephant.detector.right));
    });

    testWidgets('repeated updates inside the goal do not fire again', (
      tester,
    ) async {
      var reached = 0;
      final elephant = ElephantGoal(
        position: Vector2(400, 300),
        onReached: () => reached++,
      );
      final scene = await _mount(
        tester,
        kidAt: Vector2(400, 300),
        elephant: elephant,
      );

      scene.advance(frames: 600);
      expect(reached, 1);

      // Leaving and coming back does not fire either.
      scene.kid.position.setValues(100, 100);
      scene.advance(frames: 10);
      scene.kid.position.setValues(400, 300);
      scene.advance(frames: 10);
      expect(reached, 1);
    });

    testWidgets('reset lets the goal fire again on a retry', (tester) async {
      var reached = 0;
      final elephant = ElephantGoal(
        position: Vector2(400, 300),
        onReached: () => reached++,
      );
      final scene = await _mount(
        tester,
        kidAt: Vector2(400, 300),
        elephant: elephant,
      );
      scene.advance();
      elephant.reset();
      scene.advance();
      expect(reached, 2);
    });

    testWidgets('the goal follows the Elephant if it is repositioned', (
      tester,
    ) async {
      var reached = 0;
      final elephant = ElephantGoal(
        position: Vector2(700, 500),
        onReached: () => reached++,
      );
      final scene = await _mount(
        tester,
        kidAt: Vector2(200, 200),
        elephant: elephant,
      );
      scene.advance();
      expect(reached, 0);

      elephant.position.setValues(200, 200);
      scene.advance();
      expect(reached, 1);
    });
  });

  group('regressions', () {
    // B2: walk frames differ in width and were swapped after moving, so the
    // Tiger's sprite poked up to 5.8px past the world edge.
    testWidgets('the Tiger sprite stays inside the world while animating', (
      tester,
    ) async {
      final tiger = Tiger(position: Vector2(650, 300));
      final scene = await _mount(
        tester,
        kidAt: Vector2(799, 300),
        tiger: tiger,
      );
      for (var i = 0; i < 240; i++) {
        scene.advance();
        expect(
          tiger.position.x + tiger.size.x / 2,
          lessThanOrEqualTo(800 + _tolerance),
        );
      }
    });
  });
}
