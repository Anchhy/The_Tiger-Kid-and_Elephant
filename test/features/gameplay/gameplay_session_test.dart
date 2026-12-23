import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tiger_kid_elephant/features/gameplay/character_sprites.dart';
import 'package:tiger_kid_elephant/features/gameplay/gameplay.dart';

/// Flame's Vector2 stores float32; compare positions to well below a pixel.
const double _tolerance = 0.01;

/// A level game set up as `GameplaySession` documents. Records every outcome
/// that actually takes effect (what `outcomes` listeners receive).
class _SessionGame extends KidMovementGame
    with LevelOutcomeEvents, GameplaySession {
  final List<LevelOutcome> fired = [];

  @override
  void reportOutcome(LevelOutcome outcome) {
    final before = this.outcome;
    super.reportOutcome(outcome);
    if (before == null && this.outcome != null) {
      fired.add(outcome);
    }
  }
}

class _Scene {
  _Scene(this.game, this.kid, this.tiger, this.elephant);

  final _SessionGame game;
  final Kid kid;
  final Tiger? tiger;
  final ElephantGoal? elephant;

  void advance({int frames = 1, double dt = 1 / 60}) {
    for (var i = 0; i < frames; i++) {
      game.update(dt);
    }
  }
}

Future<_Scene> _mount(
  WidgetTester tester, {
  Vector2? kidAt,
  Tiger? tiger,
  ElephantGoal? elephant,
  WallMap? walls,
}) async {
  await tester.runAsync(() async {
    for (final image in [
      CharacterSprites.kidReadMap,
      ...CharacterSprites.kidWalk,
      ...CharacterSprites.kidRun,
      ...CharacterSprites.tigerWalk,
      CharacterSprites.elephant,
    ]) {
      await Sprite.load(image);
    }
  });

  final game = _SessionGame();
  final kid = Kid(
    movement: game.movement,
    initialPosition: kidAt ?? Vector2(300, 300),
  );
  game.attachKid(kid);
  if (walls != null) game.walls = walls;
  if (tiger != null) game.addTiger(tiger);
  if (elephant != null) game.setElephantGoal(elephant);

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
  return _Scene(game, kid, tiger, elephant);
}

/// A Tiger that never moves on its own, for placing it precisely.
Tiger _stillTiger(Vector2 at) => Tiger(
  position: at,
  brain: TigerBrain(
    config: const TigerConfig(chaseSpeed: 0, requireLineOfSight: false),
  ),
);

void main() {
  group('win condition', () {
    testWidgets('reaching the Elephant wins exactly once and freezes play', (
      tester,
    ) async {
      final scene = await _mount(
        tester,
        elephant: ElephantGoal(position: Vector2(500, 300)),
      );
      final game = scene.game;
      expect(game.sessionState, GameSessionState.playing);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      scene.advance(frames: 180);
      final stoppedAt = scene.kid.position.clone();
      scene.advance(frames: 120); // still holding D
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);

      expect(game.fired, [LevelOutcome.elephantReached]);
      expect(game.outcome, LevelOutcome.elephantReached);
      expect(game.sessionState, GameSessionState.won);
      expect(game.isPlaying, isFalse);
      expect(scene.kid.enabled, isFalse);
      // Frozen inside the goal rather than walking on past it.
      expect(scene.kid.position, stoppedAt);
      expect(
        scene.elephant!.detector.contains(stoppedAt.x, stoppedAt.y),
        isTrue,
      );
    });

    testWidgets('a Tiger touching the Kid after a win changes nothing', (
      tester,
    ) async {
      final tiger = _stillTiger(Vector2(700, 100));
      final scene = await _mount(
        tester,
        kidAt: Vector2(500, 300),
        tiger: tiger,
        elephant: ElephantGoal(position: Vector2(500, 300)),
      );
      scene.advance();
      expect(scene.game.sessionState, GameSessionState.won);

      tiger.position.setFrom(scene.kid.position);
      scene.advance(frames: 30);

      expect(scene.game.fired, [LevelOutcome.elephantReached]);
      expect(scene.game.sessionState, GameSessionState.won);
    });

    testWidgets('the win takes the Elephant goal over from onReached', (
      tester,
    ) async {
      var externalCalls = 0;
      final goal = ElephantGoal(
        position: Vector2(300, 300),
        onReached: () => externalCalls++,
      );
      final scene = await _mount(tester, elephant: goal);
      scene.advance();
      expect(scene.game.fired, [LevelOutcome.elephantReached]);
      expect(externalCalls, 0);
    });
  });

  group('game over', () {
    testWidgets('a chasing Tiger catching the Kid ends the game once', (
      tester,
    ) async {
      final tiger = Tiger(position: Vector2(150, 300));
      final scene = await _mount(tester, tiger: tiger);

      scene.advance(frames: 120);

      expect(scene.game.fired, [LevelOutcome.tigerCaughtKid]);
      expect(scene.game.sessionState, GameSessionState.lost);
      expect(tiger.enabled, isFalse);
      expect(scene.kid.enabled, isFalse);

      final tigerAt = tiger.position.clone();
      scene.advance(frames: 120);
      expect(scene.game.fired, hasLength(1));
      expect(tiger.position, tigerAt);
    });

    testWidgets('keyboard input does not move the Kid after game over', (
      tester,
    ) async {
      final scene = await _mount(tester, tiger: _stillTiger(Vector2(300, 300)));
      scene.advance();
      expect(scene.game.sessionState, GameSessionState.lost);
      final frozenAt = scene.kid.position.clone();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
      scene.advance(frames: 60);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);

      expect(scene.kid.position, frozenAt);
    });

    testWidgets('a Tiger out of reach does not end the game', (tester) async {
      final scene = await _mount(tester, tiger: _stillTiger(Vector2(700, 550)));
      scene.advance(frames: 120);
      expect(scene.game.sessionState, GameSessionState.playing);
      expect(scene.game.fired, isEmpty);
    });

    testWidgets('boxes that only touch do not count as caught', (tester) async {
      // Kid box 48 wide, Tiger box 64 wide: touching at 56px apart.
      final tiger = _stillTiger(Vector2(356, 300));
      final scene = await _mount(tester, tiger: tiger);
      scene.advance();
      expect(scene.game.isPlaying, isTrue);

      tiger.position.x = 355;
      scene.advance();
      expect(scene.game.sessionState, GameSessionState.lost);
    });

    testWidgets('a long frame cannot carry the Kid through a Tiger', (
      tester,
    ) async {
      // 120px apart: no overlap before the frame. One 1.5s frame walks the
      // Kid 255px right, past the Tiger and clear of it on the far side.
      final tiger = _stillTiger(Vector2(420, 300));
      final scene = await _mount(tester, tiger: tiger);
      scene.advance();
      expect(scene.game.isPlaying, isTrue);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      scene.advance(dt: 1.5);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);

      expect(scene.kid.position.x - tiger.position.x, greaterThan(56));
      expect(scene.game.fired, [LevelOutcome.tigerCaughtKid]);
    });

    testWidgets('moving the Kid between frames is not a catch on the way', (
      tester,
    ) async {
      // A host (or a respawn) placing the Kid is a jump, not a walk past.
      final scene = await _mount(tester, tiger: _stillTiger(Vector2(420, 300)));
      scene.advance();
      scene.kid.position.setValues(600, 300);
      scene.advance();
      expect(scene.game.isPlaying, isTrue);
    });

    testWidgets('an outcome reported by the host also freezes play', (
      tester,
    ) async {
      final tiger = Tiger(position: Vector2(150, 300));
      final scene = await _mount(tester, tiger: tiger);
      scene.game.reportOutcome(LevelOutcome.tigerCaughtKid);
      expect(tiger.enabled, isFalse);
      expect(scene.kid.enabled, isFalse);
    });
  });

  group('retry', () {
    testWidgets('restores the initial state of the attempt', (tester) async {
      final tiger = Tiger(
        position: Vector2(150, 300),
        brain: TigerBrain(
          patrolRoute: const [(x: 150, y: 300), (x: 150, y: 500)],
        ),
      );
      final elephant = ElephantGoal(position: Vector2(700, 100));
      final scene = await _mount(tester, tiger: tiger, elephant: elephant);
      final game = scene.game;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      scene.advance(frames: 240);
      expect(game.sessionState, GameSessionState.lost);

      game.retry();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);

      expect(game.sessionState, GameSessionState.playing);
      expect(game.outcome, isNull);
      expect(game.attempt, 2);
      expect(scene.kid.position, Vector2(300, 300));
      expect(scene.kid.enabled, isTrue);
      expect(tiger.position, Vector2(150, 300));
      expect(tiger.enabled, isTrue);
      expect(tiger.state, TigerState.prowling);
      expect(tiger.brain.patrolIndex, 0);
      expect(tiger.brain.lastSeenTarget, isNull);
      expect(elephant.reached, isFalse);
      expect(game.movement.pressedDirections, isEmpty);
    });

    testWidgets('adds no components and fires one outcome per attempt', (
      tester,
    ) async {
      final scene = await _mount(
        tester,
        elephant: ElephantGoal(position: Vector2(300, 300)),
      );
      final game = scene.game;
      scene.advance();
      final children = game.children.length;
      final kid = game.kid;

      for (var attempt = 0; attempt < 5; attempt++) {
        game.retry();
        scene.advance(frames: 10);
      }
      await tester.pump(const Duration(milliseconds: 16));

      expect(game.children.length, children);
      expect(game.kid, same(kid));
      expect(game.tigers, isEmpty);
      expect(game.fired, List.filled(6, LevelOutcome.elephantReached));
      expect(game.attempt, 6);
    });

    testWidgets('movement works normally after retry', (tester) async {
      final scene = await _mount(tester, tiger: _stillTiger(Vector2(300, 300)));
      scene.advance();
      expect(scene.game.sessionState, GameSessionState.lost);

      // Move the Tiger off the spawn so the retried attempt is not lost.
      scene.game.retry();
      scene.tiger!.position.setValues(700, 550);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
      scene.advance(frames: 30);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);

      expect(scene.kid.position.x, closeTo(300, _tolerance));
      expect(
        scene.kid.position.y,
        closeTo(300 + scene.game.movement.walkSpeed * 0.5, _tolerance),
      );
    });

    testWidgets('a key held through game over does not move the Kid after '
        'retry', (tester) async {
      final scene = await _mount(
        tester,
        tiger: Tiger(position: Vector2(150, 300)),
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      scene.advance(frames: 240);
      expect(scene.game.sessionState, GameSessionState.lost);

      scene.game.retry();
      scene.tiger!.enabled = false; // keep the Tiger out of this check
      scene.advance(frames: 30); // no new key events
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);

      expect(scene.kid.position, Vector2(300, 300));
    });

    testWidgets('wall collision still works after retry', (tester) async {
      final wall = WallMap(const [WallRect(400, 0, 20, 600)]);
      final scene = await _mount(
        tester,
        walls: wall,
        tiger: _stillTiger(Vector2(300, 300)),
      );
      scene.advance();
      scene.game.retry();
      scene.tiger!.position.setValues(100, 550);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      for (var i = 0; i < 120; i++) {
        scene.advance();
        expect(
          wall.overlaps(
            scene.kid.position.x,
            scene.kid.position.y,
            scene.kid.collisionSize.x / 2,
            scene.kid.collisionSize.y / 2,
          ),
          isFalse,
        );
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);

      expect(
        scene.kid.position.x,
        closeTo(400 - scene.kid.collisionSize.x / 2, _tolerance),
      );
      expect(scene.tiger!.walls, same(wall));
    });

    testWidgets('the level can be won after losing', (tester) async {
      final tiger = _stillTiger(Vector2(300, 300));
      final scene = await _mount(
        tester,
        tiger: tiger,
        elephant: ElephantGoal(position: Vector2(600, 300)),
      );
      scene.advance();
      expect(scene.game.sessionState, GameSessionState.lost);

      scene.game.retry();
      tiger.position.setValues(100, 550);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      scene.advance(frames: 180);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);

      expect(scene.game.fired, [
        LevelOutcome.tigerCaughtKid,
        LevelOutcome.elephantReached,
      ]);
    });

    testWidgets('resumes an engine the host paused on the outcome', (
      tester,
    ) async {
      final scene = await _mount(tester, tiger: _stillTiger(Vector2(300, 300)));
      scene.advance();
      scene.game.pauseEngine(); // what GameScreen does on an outcome
      scene.game.retry();
      expect(scene.game.paused, isFalse);
    });
  });

  group('wiring', () {
    testWidgets('walls set after adding a Tiger reach the Tiger', (
      tester,
    ) async {
      final tiger = _stillTiger(Vector2(100, 100));
      final scene = await _mount(tester, tiger: tiger);
      final wall = WallMap(const [WallRect(0, 0, 10, 10)]);
      scene.game.walls = wall;
      expect(tiger.walls, same(wall));
      expect(scene.kid.walls, same(wall));
    });

    testWidgets('replacing the Kid retargets the Tiger and the goal', (
      tester,
    ) async {
      final tiger = _stillTiger(Vector2(100, 100));
      final goal = ElephantGoal(position: Vector2(700, 500));
      final scene = await _mount(tester, tiger: tiger, elephant: goal);
      final replacement = Kid(
        movement: scene.game.movement,
        initialPosition: Vector2(400, 300),
      );
      scene.game.attachKid(replacement);
      expect(tiger.target, same(replacement));
      expect(goal.visitor, same(replacement));
    });
  });
}
