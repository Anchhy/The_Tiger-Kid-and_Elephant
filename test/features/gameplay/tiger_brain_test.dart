import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_brain.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_navigator.dart';
import 'package:tiger_kid_elephant/features/gameplay/collision/wall_map.dart';

const _bounds = (width: 2000.0, height: 2000.0);
const _size = (width: 100.0, height: 60.0);
const _box = (width: 64.0, height: 44.0);
const _config = TigerConfig(); // detection 220, lose 300, delay 1s

/// Steps [brain] [frames] times from [from] and returns the final position.
/// Fails if the Tiger's collision box ever overlaps a wall.
GamePoint _run(
  TigerBrain brain,
  GamePoint from, {
  GamePoint? target,
  GamePoint? Function(int frame)? targetAt,
  int frames = 1,
  double dt = 1 / 60,
  WallMap? walls,
}) {
  var p = from;
  for (var i = 0; i < frames; i++) {
    p = brain.step(
      self: p,
      target: targetAt != null ? targetAt(i) : target,
      dt: dt,
      bounds: _bounds,
      size: _size,
      walls: walls,
      collisionSize: _box,
    );
    if (walls != null) {
      expect(
        walls.overlaps(p.x, p.y, _box.width / 2, _box.height / 2),
        isFalse,
        reason: 'frame $i: Tiger at $p is inside a wall',
      );
    }
  }
  return p;
}

double _dist(GamePoint a, GamePoint b) =>
    math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

class _FixedNavigator implements TigerNavigator {
  _FixedNavigator(this.waypoint);

  final GamePoint waypoint;
  int calls = 0;

  @override
  GamePoint nextWaypoint({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required WallMap walls,
  }) {
    calls++;
    return waypoint;
  }
}

void main() {
  const start = (x: 1000.0, y: 1000.0);

  group('Tiger movement', () {
    test('stands still while prowling without a patrol route', () {
      final brain = TigerBrain();
      final p = _run(brain, start, frames: 60);
      expect(p, start);
      expect(brain.velocity, (x: 0.0, y: 0.0));
    });

    final directions = <String, GamePoint>{
      'right': (x: 1, y: 0),
      'left': (x: -1, y: 0),
      'down': (x: 0, y: 1),
      'up': (x: 0, y: -1),
    };
    for (final MapEntry(key: name, value: dir) in directions.entries) {
      test('chases $name at chaseSpeed', () {
        final brain = TigerBrain();
        final target = (x: start.x + dir.x * 200, y: start.y + dir.y * 200);
        final p = _run(brain, start, target: target, frames: 30);
        final moved = _config.chaseSpeed * 0.5;
        expect(p.x, closeTo(start.x + dir.x * moved, 1e-9));
        expect(p.y, closeTo(start.y + dir.y * moved, 1e-9));
      });
    }

    test('diagonal chase is not faster than chaseSpeed', () {
      final brain = TigerBrain();
      final p = _run(brain, start, target: (x: 1120, y: 880), frames: 30);
      expect(_dist(p, start), closeTo(_config.chaseSpeed * 0.5, 1e-9));
    });

    test('covers the same distance at 30, 60 and 144 fps', () {
      GamePoint at(int fps) => _run(
        TigerBrain(),
        start,
        target: (x: 1150, y: 1100), // 180px: inside detection range
        frames: fps,
        dt: 1 / fps,
      );
      final a = at(30);
      final b = at(60);
      final c = at(144);
      expect(b.x, closeTo(a.x, 1e-6));
      expect(b.y, closeTo(a.y, 1e-6));
      expect(c.x, closeTo(a.x, 1e-6));
      expect(c.y, closeTo(a.y, 1e-6));
    });

    test('patrols its route in order at prowlSpeed and loops', () {
      final brain = TigerBrain(
        patrolRoute: const [(x: 1000, y: 1000), (x: 1080, y: 1000)],
      );
      // First waypoint is where it stands, so it heads for the second.
      var p = _run(brain, start, frames: 30);
      expect(p.x, closeTo(1000 + _config.prowlSpeed * 0.5, 1e-9));
      expect(brain.patrolIndex, 1);

      // Reaches the second waypoint, then turns back towards the first.
      p = _run(brain, p, frames: 60);
      expect(brain.patrolIndex, 0);
      expect(p.x, lessThan(1080));
    });

    test('never leaves the world', () {
      final brain = TigerBrain();
      final p = _run(brain, (x: 80, y: 60), target: (x: 0, y: 0), frames: 120);
      expect(p.x, _size.width / 2);
      expect(p.y, _size.height / 2);
    });

    test('stops flush against a wall instead of passing through', () {
      final brain = TigerBrain(
        config: const TigerConfig(requireLineOfSight: false),
      );
      final wall = WallMap(const [WallRect(1100, 0, 20, 2000)]);
      final p = _run(
        brain,
        start,
        target: (x: 1180, y: 1000),
        frames: 120,
        walls: wall,
      );
      expect(p.x, closeTo(1100 - _box.width / 2, 1e-9));
      expect(brain.isChasing, isTrue);
    });

    test('does not tunnel through a wall on a long frame', () {
      final brain = TigerBrain(
        config: const TigerConfig(requireLineOfSight: false),
      );
      final wall = WallMap(const [WallRect(1100, 0, 20, 2000)]);
      final p = _run(
        brain,
        start,
        target: (x: 1180, y: 1000),
        dt: 5,
        walls: wall,
      );
      expect(p.x, closeTo(1100 - _box.width / 2, 1e-9));
    });

    test('slides along a wall towards a target diagonally beyond it', () {
      final brain = TigerBrain(
        config: const TigerConfig(requireLineOfSight: false),
      );
      final wall = WallMap(const [WallRect(1040, 0, 20, 2000)]);
      final p = _run(
        brain,
        start,
        target: (x: 1150, y: 1150),
        frames: 60,
        walls: wall,
      );
      expect(p.x, closeTo(1040 - _box.width / 2, 1e-9));
      expect(p.y, greaterThan(1050));
    });

    test('does not jitter once it is on top of its target', () {
      final brain = TigerBrain();
      final p = _run(brain, start, target: (x: 1001, y: 1000), frames: 10);
      expect(p, start);
      expect(brain.velocity, (x: 0.0, y: 0.0));
      expect(brain.isChasing, isTrue);
    });
  });

  group('detection', () {
    test('detects a target inside the detection range', () {
      final brain = TigerBrain();
      _run(brain, start, target: (x: 1150, y: 1000));
      expect(brain.state, TigerState.chasing);
    });

    test('detects a target exactly at the detection range', () {
      final brain = TigerBrain();
      _run(brain, start, target: (x: 1000 + _config.detectionRange, y: 1000));
      expect(brain.isChasing, isTrue);
    });

    test('ignores a target outside the detection range', () {
      final brain = TigerBrain();
      final p = _run(brain, start, target: (x: 1221, y: 1000), frames: 60);
      expect(brain.state, TigerState.prowling);
      expect(p, start);
    });

    test('ignores a missing target', () {
      final brain = TigerBrain();
      _run(brain, start, frames: 10);
      expect(brain.state, TigerState.prowling);
    });

    test('a wall blocks line of sight', () {
      final wall = WallMap(const [WallRect(1050, 900, 20, 200)]);
      final brain = TigerBrain();
      _run(brain, start, target: (x: 1150, y: 1000), walls: wall, frames: 30);
      expect(brain.state, TigerState.prowling);
      expect(
        brain.canSee(start, (x: 1150, y: 1000), 220, WallMap.empty),
        isTrue,
      );
    });

    test('line of sight can be turned off', () {
      final wall = WallMap(const [WallRect(1050, 900, 20, 200)]);
      final brain = TigerBrain(
        config: const TigerConfig(requireLineOfSight: false),
      );
      _run(brain, start, target: (x: 1150, y: 1000), walls: wall);
      expect(brain.isChasing, isTrue);
    });

    test('detection range is configurable', () {
      final brain = TigerBrain(
        config: const TigerConfig(detectionRange: 50, loseRange: 80),
      );
      _run(brain, start, target: (x: 1100, y: 1000));
      expect(brain.isChasing, isFalse);
      _run(brain, start, target: (x: 1040, y: 1000));
      expect(brain.isChasing, isTrue);
    });
  });

  group('chase activation and termination', () {
    test('keeps chasing a target between detection and lose range', () {
      final brain = TigerBrain(config: const TigerConfig(chaseSpeed: 0));
      _run(brain, start, target: (x: 1200, y: 1000));
      expect(brain.isChasing, isTrue);
      // 260px: too far to be detected, but close enough to keep a chase.
      _run(brain, start, target: (x: 1260, y: 1000), frames: 600);
      expect(brain.isChasing, isTrue);
    });

    test('gives up only after the target is unseen for loseDelay', () {
      final brain = TigerBrain(config: const TigerConfig(chaseSpeed: 0));
      _run(brain, start, target: (x: 1200, y: 1000));

      // 0.9s out of range: still chasing.
      _run(brain, start, target: (x: 1400, y: 1000), frames: 54);
      expect(brain.isChasing, isTrue);

      // Past 1s: gives up and goes back to prowling.
      _run(brain, start, target: (x: 1400, y: 1000), frames: 7);
      expect(brain.state, TigerState.prowling);
      expect(brain.lastSeenTarget, isNull);
    });

    test('heads to where it last saw the target while searching', () {
      final brain = TigerBrain();
      _run(brain, start, target: (x: 1100, y: 1000));
      // The target vanishes (e.g. hides behind a wall).
      final p = _run(brain, start, frames: 30);
      expect(brain.lastSeenTarget, (x: 1100.0, y: 1000.0));
      expect(p.x, greaterThan(start.x));
      expect(p.y, start.y);
    });

    test('seeing the target again resets the give-up timer', () {
      final brain = TigerBrain(config: const TigerConfig(chaseSpeed: 0));
      _run(brain, start, target: (x: 1200, y: 1000));
      for (var i = 0; i < 5; i++) {
        _run(brain, start, target: (x: 1400, y: 1000), frames: 50); // 0.83s
        _run(brain, start, target: (x: 1200, y: 1000)); // spotted again
      }
      expect(brain.isChasing, isTrue);
    });

    test('resumes patrol at the nearest waypoint after giving up', () {
      final brain = TigerBrain(
        config: const TigerConfig(chaseSpeed: 0),
        patrolRoute: const [(x: 0, y: 0), (x: 990, y: 990), (x: 1900, y: 0)],
      );
      _run(brain, start, target: (x: 1100, y: 1000));
      _run(brain, start, frames: 61);
      expect(brain.state, TigerState.prowling);
      expect(brain.patrolIndex, 1);
    });

    test('can detect the target again after giving up', () {
      final brain = TigerBrain(config: const TigerConfig(chaseSpeed: 0));
      _run(brain, start, target: (x: 1100, y: 1000));
      _run(brain, start, frames: 61);
      expect(brain.isChasing, isFalse);
      _run(brain, start, target: (x: 1100, y: 1000));
      expect(brain.isChasing, isTrue);
    });

    test('reset returns to prowling and forgets the target', () {
      final brain = TigerBrain();
      _run(brain, start, target: (x: 1100, y: 1000));
      brain.reset();
      expect(brain.state, TigerState.prowling);
      expect(brain.lastSeenTarget, isNull);
      expect(brain.velocity, (x: 0.0, y: 0.0));
    });

    test('uses its navigator to choose where to go', () {
      final navigator = _FixedNavigator((x: 1000, y: 1300));
      final brain = TigerBrain(navigator: navigator);
      final p = _run(brain, start, target: (x: 1100, y: 1000), frames: 10);
      expect(navigator.calls, 10);
      expect(p.x, start.x); // straight down to the navigator's waypoint
      expect(p.y, greaterThan(start.y));
    });
  });

  group('stable state transitions', () {
    int countTransitions(TigerBrain brain, GamePoint? Function(int) targetAt) {
      var changes = 0;
      var last = brain.state;
      for (var i = 0; i < 600; i++) {
        _run(brain, start, targetAt: (_) => targetAt(i));
        if (brain.state != last) {
          changes++;
          last = brain.state;
        }
      }
      return changes;
    }

    test('a target hovering at the detection edge switches state once', () {
      final brain = TigerBrain(config: const TigerConfig(chaseSpeed: 0));
      final changes = countTransitions(
        brain,
        (i) => (x: i.isEven ? 1215.0 : 1225.0, y: 1000.0),
      );
      expect(changes, 1);
      expect(brain.isChasing, isTrue);
    });

    test('a target hovering at the lose edge does not end the chase', () {
      final brain = TigerBrain(config: const TigerConfig(chaseSpeed: 0));
      _run(brain, start, target: (x: 1100, y: 1000));
      final changes = countTransitions(
        brain,
        (i) => (x: i.isEven ? 1295.0 : 1305.0, y: 1000.0),
      );
      expect(changes, 0);
      expect(brain.isChasing, isTrue);
    });

    test('a briefly blocked view does not end the chase', () {
      final brain = TigerBrain(config: const TigerConfig(chaseSpeed: 0));
      _run(brain, start, target: (x: 1100, y: 1000));
      // Target flickers in and out of view every 10 frames.
      final changes = countTransitions(
        brain,
        (i) => (i ~/ 10).isEven ? (x: 1100.0, y: 1000.0) : null,
      );
      expect(changes, 0);
    });
  });

  group('regressions', () {
    // B3: at low frame rates each step overshot the waypoint, so the Tiger
    // bounced around its first waypoint and the patrol never progressed.
    for (final fps in [60, 30, 10, 5]) {
      test('patrol visits every waypoint at $fps fps', () {
        final brain = TigerBrain(
          patrolRoute: const [(x: 100, y: 100), (x: 300, y: 100)],
        );
        var p = (x: 100.0, y: 100.0);
        final visited = <int>{};
        for (var i = 0; i < fps * 12; i++) {
          p = brain.step(
            self: p,
            target: null,
            dt: 1 / fps,
            bounds: _bounds,
            size: _size,
          );
          visited.add(brain.patrolIndex);
        }
        expect(visited, {0, 1});
      });
    }

    // B3b: the same overshoot made a chasing Tiger jitter around a Kid
    // standing still (130 <-> 160 at 5 fps).
    test('a chasing Tiger settles on a still target at 5 fps', () {
      final brain = TigerBrain();
      var p = (x: 100.0, y: 100.0);
      for (var i = 0; i < 20; i++) {
        p = brain.step(
          self: p,
          target: (x: 140, y: 100),
          dt: 0.2,
          bounds: _bounds,
          size: _size,
        );
        expect(p.x, lessThanOrEqualTo(140));
      }
      expect(p, (x: 140.0, y: 100.0));
    });

    test('reset also restarts the patrol route', () {
      final brain = TigerBrain(
        patrolRoute: const [(x: 1000, y: 1000), (x: 1080, y: 1000)],
      );
      _run(brain, start, frames: 30);
      expect(brain.patrolIndex, 1);
      brain.reset();
      expect(brain.patrolIndex, 0);
    });
  });

  group('targets the Tiger cannot reach', () {
    // A 1x5 strip of 100px tiles. A small block on the middle tile's centre
    // closes the tile to the navigator but leaves a sight line above it, like
    // a Kid seen across a Tiger-only safe tile.
    const block = WallRect(230, 30, 40, 40);
    final cut = WallMap(const [block]);
    const kid = (x: 450.0, y: 20.0);
    const bounds = (width: 500.0, height: 100.0);

    TigerBrain brain() => TigerBrain(
      config: const TigerConfig(detectionRange: 500, loseRange: 500),
      navigator: GridNavigator(tileSize: 100, rows: 1, cols: 5),
    );

    GamePoint run(TigerBrain brain, GamePoint from, WallMap walls, int frames) {
      var p = from;
      for (var i = 0; i < frames; i++) {
        p = brain.step(
          self: p,
          target: kid,
          dt: 1 / 60,
          bounds: bounds,
          size: (width: 20, height: 20),
          walls: walls,
          collisionSize: (width: 20, height: 20),
        );
      }
      return p;
    }

    test('a visible but unreachable Kid is ignored, not camped at', () {
      final tiger = brain();
      const start = (x: 50.0, y: 20.0);
      expect(tiger.canSee(start, kid, 500, cut), isTrue);
      final end = run(tiger, start, cut, 180);
      expect(tiger.state, TigerState.prowling);
      expect(end, start);
    });

    test('the same Kid is chased once a route opens', () {
      final tiger = brain();
      run(tiger, (x: 50.0, y: 20.0), WallMap.empty, 1);
      expect(tiger.state, TigerState.chasing);
    });

    test('a chase ends when the way to the Kid closes', () {
      final tiger = brain();
      const at = (x: 50.0, y: 20.0);
      run(tiger, at, WallMap.empty, 1);
      expect(tiger.state, TigerState.chasing);
      // Held in place, so only the closed route changes; loseDelay is 1s.
      for (var i = 0; i < 70; i++) {
        run(tiger, at, cut, 1);
      }
      expect(tiger.state, TigerState.prowling);
    });
  });
}
