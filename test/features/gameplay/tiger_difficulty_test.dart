import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_brain.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_difficulty.dart';
import 'package:tiger_kid_elephant/features/gameplay/collision/wall_map.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/movement/movement_state.dart';

import 'maze_test_assets.dart';

const _tile = 128.0;
final _walk = MovementState().walkSpeed;

TigerDifficulty _of(LevelConfig level) => TigerDifficulty.fromObstacle(
  level.tigers.first,
  tileSize: _tile,
  kidWalkSpeed: _walk,
);

void main() {
  final village = _of(villageTrailLevel);
  final river = _of(riverCrossingLevel);
  final jungle = _of(testLevel(thirdLevelId));

  test('Levels 1 and 2 keep exactly the tuning in their maze files', () {
    expect(village.chaseCapped, isFalse);
    expect(village.chaseSpeed, const TigerConfig().chaseSpeed);
    expect(village.prowlSpeed, closeTo(_tile / 1.2, 1e-9));
    expect(river.chaseCapped, isFalse);
    expect(river.chaseSpeed, closeTo(_tile / 0.8, 1e-9));
    expect(river.prowlSpeed, closeTo(_tile / 0.9, 1e-9));
  });

  test('Level 3 chase is capped below the Kid walk, still the fastest', () {
    // The file asks for 0.7 s/tile (183 px/s), faster than the 170 px/s walk.
    expect(jungle.requestedChaseSpeed, greaterThan(_walk));
    expect(jungle.chaseCapped, isTrue);
    expect(jungle.chaseSpeed, closeTo(_walk * 0.95, 1e-9));
    expect(jungle.chaseSpeed, lessThan(_walk));
    expect(jungle.chaseSpeed, greaterThan(river.chaseSpeed));
    expect(jungle.prowlSpeed, closeTo(_tile / 0.8, 1e-9));
  });

  test('detection grows with the level alert radius', () {
    expect(village.detectionRange, 2 * _tile);
    expect(jungle.detectionRange, 3 * _tile);
    expect(jungle.loseRange, 4 * _tile);
    final config = jungle.toConfig();
    expect(config.detectionRange, 3 * _tile);
    expect(config.loseRange, 4 * _tile);
    expect(config.chaseSpeed, jungle.chaseSpeed);
    expect(config.prowlSpeed, jungle.prowlSpeed);
  });

  test('a prowling Tiger is never faster than a chasing one', () {
    const fastPatrol = TigerDifficulty(
      secondsPerTile: 0.5,
      chaseSecondsPerTile: 0.9,
      alertRadiusTiles: 2,
      tileSize: _tile,
      kidWalkSpeed: 170,
    );
    expect(fastPatrol.prowlSpeed, fastPatrol.chaseSpeed);
  });

  test('a walking Kid pulls away from the Level 3 Tiger in a chase', () {
    final brain = TigerBrain(config: jungle.toConfig());
    const bounds = (width: 4000.0, height: 1000.0);
    var tiger = (x: 100.0, y: 500.0);
    var kid = (x: 300.0, y: 500.0);
    const dt = 1 / 60;
    for (var frame = 0; frame < 5 * 60; frame++) {
      kid = (x: kid.x + _walk * dt, y: kid.y);
      tiger = brain.step(
        self: tiger,
        target: kid,
        dt: dt,
        bounds: bounds,
        size: (width: 100, height: 72),
        walls: WallMap.empty,
      );
    }
    // Detected at the start, then the gap only grows.
    expect(kid.x - tiger.x, greaterThan(200));
  });
}
