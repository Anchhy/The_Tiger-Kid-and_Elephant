import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tiger_kid_elephant/features/gameplay/character_sprites.dart';
import 'package:tiger_kid_elephant/features/gameplay/gameplay.dart';

/// The default test surface is 800x600, so the game is the same size.
const double _worldWidth = 800;
const double _worldHeight = 600;

/// Flame's Vector2 stores float32, so positions accumulated over many frames
/// drift by a few ten-thousandths of a pixel; compare to well below a pixel.
const double _tolerance = 0.01;

/// Mounts [game] in a real [GameWidget] and waits for the Kid's sprites.
///
/// After this returns, the test drives the game by calling `update` directly
/// (and never pumps frames) so every step uses an exact, deterministic dt.
Future<Kid> _mount(WidgetTester tester, KidMovementGame game) async {
  // Same approach as level_integration_test: warm Flame's image cache with
  // real IO first, so loading inside the widget tree needs no real async.
  await tester.runAsync(() async {
    for (final image in [
      CharacterSprites.kidReadMap,
      ...CharacterSprites.kidWalk,
      ...CharacterSprites.kidRun,
    ]) {
      await Sprite.load(image);
    }
  });
  await tester.pumpWidget(GameWidget(game: game));
  for (var i = 0; i < 5 && !(game.kid?.isMounted ?? false); i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  final kid = game.kid!;
  expect(kid.isMounted, isTrue);
  return kid;
}

/// Runs [frames] game updates of [dt] seconds each.
void _advance(KidMovementGame game, {int frames = 1, double dt = 1 / 60}) {
  for (var i = 0; i < frames; i++) {
    game.update(dt);
  }
}

/// Holds [keys] through the real keyboard pipeline, runs [body], releases.
Future<void> _holding(
  WidgetTester tester,
  List<LogicalKeyboardKey> keys,
  void Function() body,
) async {
  for (final key in keys) {
    await tester.sendKeyDownEvent(key);
  }
  body();
  for (final key in keys) {
    await tester.sendKeyUpEvent(key);
  }
}

KidMovementGame _gameWithKidAt(Vector2 start) {
  final game = KidMovementGame();
  game.attachKid(Kid(movement: game.movement, initialPosition: start));
  return game;
}

void main() {
  group('WASD keyboard movement', () {
    final cases = <LogicalKeyboardKey, Vector2>{
      LogicalKeyboardKey.keyW: Vector2(0, -1),
      LogicalKeyboardKey.keyA: Vector2(-1, 0),
      LogicalKeyboardKey.keyS: Vector2(0, 1),
      LogicalKeyboardKey.keyD: Vector2(1, 0),
    };

    for (final entry in cases.entries) {
      testWidgets('${entry.key.keyLabel} moves ${entry.value}', (tester) async {
        final game = _gameWithKidAt(Vector2(400, 300));
        final kid = await _mount(tester, game);
        final speed = game.movement.walkSpeed;

        await _holding(tester, [entry.key], () {
          _advance(game, frames: 30);
        });

        final expected = Vector2(400, 300) + entry.value * (speed * 0.5);
        expect(kid.position.x, closeTo(expected.x, _tolerance));
        expect(kid.position.y, closeTo(expected.y, _tolerance));

        // Releasing the key stops the Kid.
        final stopped = kid.position.clone();
        _advance(game, frames: 30);
        expect(kid.position, stopped);
      });
    }

    testWidgets('W + D moves diagonally at normal speed', (tester) async {
      final game = _gameWithKidAt(Vector2(400, 300));
      final kid = await _mount(tester, game);

      await _holding(tester, [
        LogicalKeyboardKey.keyW,
        LogicalKeyboardKey.keyD,
      ], () => _advance(game, frames: 30));

      final moved = kid.position - Vector2(400, 300);
      expect(moved.x, greaterThan(0));
      expect(moved.y, lessThan(0));
      expect(moved.x, closeTo(-moved.y, _tolerance));
      expect(moved.length, closeTo(game.movement.walkSpeed * 0.5, _tolerance));
    });

    testWidgets('A + D held together cancel out', (tester) async {
      final game = _gameWithKidAt(Vector2(400, 300));
      final kid = await _mount(tester, game);

      await _holding(tester, [
        LogicalKeyboardKey.keyA,
        LogicalKeyboardKey.keyD,
      ], () => _advance(game, frames: 30));

      expect(kid.position, Vector2(400, 300));
    });

    testWidgets('releasing one of two keys keeps the other', (tester) async {
      final game = _gameWithKidAt(Vector2(400, 300));
      final kid = await _mount(tester, game);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
      _advance(game, frames: 30);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);

      expect(kid.position.y, 300);
      expect(kid.position.x, greaterThan(400));
    });

    testWidgets('speed is the same at 30 and 120 fps', (tester) async {
      final slow = _gameWithKidAt(Vector2(200, 300));
      final slowKid = await _mount(tester, slow);
      await _holding(tester, [LogicalKeyboardKey.keyD], () {
        _advance(slow, frames: 30, dt: 1 / 30);
      });

      final fast = _gameWithKidAt(Vector2(200, 300));
      final fastKid = await _mount(tester, fast);
      await _holding(tester, [LogicalKeyboardKey.keyD], () {
        _advance(fast, frames: 120, dt: 1 / 120);
      });

      expect(fastKid.position.x, closeTo(slowKid.position.x, _tolerance));
    });
  });

  group('world bounds', () {
    testWidgets('the Kid cannot leave the game area', (tester) async {
      final game = _gameWithKidAt(Vector2(400, 300));
      final kid = await _mount(tester, game);

      for (final keys in [
        [LogicalKeyboardKey.keyW, LogicalKeyboardKey.keyA],
        [LogicalKeyboardKey.keyS, LogicalKeyboardKey.keyD],
      ]) {
        await _holding(tester, keys, () {
          for (var i = 0; i < 600; i++) {
            game.update(1 / 60);
            expect(
              kid.position.x - kid.size.x / 2,
              greaterThanOrEqualTo(-_tolerance),
            );
            expect(
              kid.position.y - kid.size.y / 2,
              greaterThanOrEqualTo(-_tolerance),
            );
            expect(
              kid.position.x + kid.size.x / 2,
              lessThanOrEqualTo(_worldWidth + _tolerance),
            );
            expect(
              kid.position.y + kid.size.y / 2,
              lessThanOrEqualTo(_worldHeight + _tolerance),
            );
          }
        });
      }
    });
  });

  group('wall collision in the game', () {
    // A vertical wall at x = 500..540 spanning the full height.
    final wall = WallMap(const [WallRect(500, 0, 40, _worldHeight)]);

    void expectOutsideWalls(Kid kid, WallMap walls) {
      expect(
        walls.overlaps(
          kid.position.x,
          kid.position.y,
          kid.collisionSize.x / 2,
          kid.collisionSize.y / 2,
        ),
        isFalse,
        reason: 'Kid at ${kid.position} is inside a wall',
      );
    }

    testWidgets('the Kid stops at a wall and never enters it', (tester) async {
      final game = _gameWithKidAt(Vector2(300, 300))..walls = wall;
      final kid = await _mount(tester, game);

      await _holding(tester, [LogicalKeyboardKey.keyD], () {
        for (var i = 0; i < 240; i++) {
          game.update(1 / 60);
          expectOutsideWalls(kid, wall);
        }
      });

      expect(kid.position.x, closeTo(500 - kid.collisionSize.x / 2, 1e-9));
    });

    testWidgets('sprinting into a wall on a long frame does not tunnel', (
      tester,
    ) async {
      final game = _gameWithKidAt(Vector2(300, 300))..walls = wall;
      final kid = await _mount(tester, game);

      await _holding(tester, [
        LogicalKeyboardKey.shiftLeft,
        LogicalKeyboardKey.keyD,
      ], () => game.update(3));

      expectOutsideWalls(kid, wall);
      expect(kid.position.x, lessThan(500));
    });

    testWidgets('the Kid slides along a wall while pressing into it', (
      tester,
    ) async {
      final game = _gameWithKidAt(Vector2(300, 300))..walls = wall;
      final kid = await _mount(tester, game);

      await _holding(
        tester,
        [LogicalKeyboardKey.keyD, LogicalKeyboardKey.keyS],
        () {
          for (var i = 0; i < 120; i++) {
            game.update(1 / 60);
            expectOutsideWalls(kid, wall);
          }
        },
      );

      expect(kid.position.x, closeTo(500 - kid.collisionSize.x / 2, 1e-9));
      expect(kid.position.y, greaterThan(400));
    });

    testWidgets('walls set after the Kid is attached are respected', (
      tester,
    ) async {
      final game = _gameWithKidAt(Vector2(300, 300));
      final kid = await _mount(tester, game);
      game.walls = wall;
      expect(kid.walls, same(wall));

      final replacement = Kid(
        movement: game.movement,
        initialPosition: Vector2(300, 300),
      );
      game.attachKid(replacement);
      expect(replacement.walls, same(wall));
    });

    testWidgets(
      'walk and run frames advance without changing the collision box',
      (tester) async {
        final game = _gameWithKidAt(Vector2(300, 300))..walls = wall;
        final kid = await _mount(tester, game);
        final box = kid.collisionSize.clone();

        // Walk up to the wall, then start sprinting against it.
        await _holding(tester, [LogicalKeyboardKey.keyD], () {
          game.update(0);
          final firstWalkFrame = kid.sprite;
          _advance(game, frames: 120);
          expect(kid.sprite, isNot(same(firstWalkFrame)));
        });
        final walkingSize = kid.size.clone();
        final firstRunArt = await Sprite.load(CharacterSprites.kidRun.first);
        await _holding(
          tester,
          [LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.keyD],
          () {
            game.update(0);
            expect(kid.sprite!.image, same(firstRunArt.image));
            for (var i = 0; i < 12; i++) {
              game.update(1 / 60);
              expectOutsideWalls(kid, wall);
            }
            expect(kid.sprite!.image, isNot(same(firstRunArt.image)));
            expect(kid.size, walkingSize);
          },
        );

        expect(kid.collisionSize, box);
      },
    );
  });

  group('regressions', () {
    testWidgets('the sprite stays inside the world when switching to run', (
      tester,
    ) async {
      final game = _gameWithKidAt(Vector2(400, 300));
      final kid = await _mount(tester, game);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      _advance(game, frames: 300);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      for (var i = 0; i < 10; i++) {
        game.update(1 / 60);
        expect(
          kid.position.x + kid.size.x / 2,
          lessThanOrEqualTo(_worldWidth + _tolerance),
        );
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    });

    // B7: after the game area shrank, an idle Kid stayed off-screen.
    testWidgets('the Kid comes back on-screen when the game area shrinks', (
      tester,
    ) async {
      final game = _gameWithKidAt(Vector2(750, 550));
      final kid = await _mount(tester, game);

      tester.view
        ..physicalSize = const Size(400, 300)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pump(const Duration(milliseconds: 16));
      game.update(1 / 60);

      expect(game.size, Vector2(400, 300));
      expect(kid.position.x + kid.size.x / 2, lessThanOrEqualTo(400.01));
      expect(kid.position.y + kid.size.y / 2, lessThanOrEqualTo(300.01));
    });
  });
}
