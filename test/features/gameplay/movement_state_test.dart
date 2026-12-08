import 'package:flutter_test/flutter_test.dart';

import 'package:tiger_kid_elephant/features/gameplay/collision/wall_map.dart';
import 'package:tiger_kid_elephant/features/gameplay/movement/movement_state.dart';

void main() {
  late MovementState state;

  setUp(() => state = MovementState());

  group('direction', () {
    test('starts idle', () {
      expect(state.direction.x, 0);
      expect(state.direction.y, 0);
      expect(state.motionState, KidMotionState.idle);
    });

    test('resolves each key direction', () {
      state.press(MovementDirection.right);
      expect(state.direction.x, 1);
      expect(state.direction.y, 0);

      state
        ..clearKeyboard()
        ..press(MovementDirection.up);
      expect(state.direction.x, 0);
      expect(state.direction.y, -1);
    });

    test('normalizes diagonal input', () {
      state
        ..press(MovementDirection.right)
        ..press(MovementDirection.up);

      expect(state.direction.x, closeTo(0.7071, 0.001));
      expect(state.direction.y, closeTo(-0.7071, 0.001));
      expect(state.motionState, KidMotionState.walking);
    });

    test('releasing keys returns to idle', () {
      state.press(MovementDirection.left);
      state.release(MovementDirection.left);
      expect(state.direction.x, 0);
      expect(state.motionState, KidMotionState.idle);
    });
  });

  group('drag input', () {
    test('ignores drags inside the dead zone', () {
      state.setDragDelta(4, 4);
      expect(state.hasDrag, isFalse);
      expect(state.direction.x, 0);
    });

    test('snaps a drag to the dominant axis', () {
      state.setDragDelta(30, 5);
      expect(state.direction.x, 1);
      expect(state.direction.y, 0);

      state.setDragDelta(-4, -40);
      expect(state.direction.x, 0);
      expect(state.direction.y, -1);

      state.clearDrag();
      expect(state.hasDrag, isFalse);
    });

    test('keyboard input takes priority over drag', () {
      state.setDragDelta(30, 0);
      state.press(MovementDirection.left);
      expect(state.direction.x, -1);
    });
  });

  group('motion and speed', () {
    test('sprint only applies while moving', () {
      state.setSprinting(true);
      expect(state.motionState, KidMotionState.idle);

      state.press(MovementDirection.right);
      expect(state.motionState, KidMotionState.running);

      state.clear();
      expect(state.motionState, KidMotionState.idle);
      expect(state.isSprinting, isFalse);
    });

    test('sprinting covers more distance than walking', () {
      const position = (x: 100.0, y: 100.0);
      const bounds = (width: 800.0, height: 450.0);
      const size = (width: 60.0, height: 100.0);

      state.press(MovementDirection.right);
      final walked = state.step(
        x: position.x,
        y: position.y,
        dt: 1,
        bounds: bounds,
        size: size,
      );

      state.setSprinting(true);
      final sprinted = state.step(
        x: position.x,
        y: position.y,
        dt: 1,
        bounds: bounds,
        size: size,
      );

      expect(sprinted.x - position.x, greaterThan(walked.x - position.x));
    });
  });

  group('bounds', () {
    const bounds = (width: 800.0, height: 450.0);
    const size = (width: 60.0, height: 100.0);

    test('idle position is unchanged', () {
      final next = state.step(
        x: 400,
        y: 225,
        dt: 1,
        bounds: bounds,
        size: size,
      );
      expect(next.x, 400);
      expect(next.y, 225);
    });

    test('clamps the player inside the playable area', () {
      state
        ..press(MovementDirection.right)
        ..press(MovementDirection.down);

      final next = state.step(
        x: 790,
        y: 440,
        dt: 10,
        bounds: bounds,
        size: size,
      );

      expect(next.x, bounds.width - size.width / 2);
      expect(next.y, bounds.height - size.height / 2);
    });

    test('clamps at the top-left edge too', () {
      state
        ..press(MovementDirection.left)
        ..press(MovementDirection.up);

      final next = state.step(x: 1, y: 1, dt: 10, bounds: bounds, size: size);

      expect(next.x, size.width / 2);
      expect(next.y, size.height / 2);
    });
  });

  group('four-direction movement', () {
    const bounds = (width: 800.0, height: 450.0);
    const size = (width: 60.0, height: 100.0);

    ({double x, double y}) stepFromCentre(double dt) =>
        state.step(x: 400, y: 225, dt: dt, bounds: bounds, size: size);

    test('W moves up by walkSpeed * dt', () {
      state.press(MovementDirection.up);
      final next = stepFromCentre(0.5);
      expect(next.x, 400);
      expect(next.y, closeTo(225 - state.walkSpeed * 0.5, 1e-9));
    });

    test('S moves down by walkSpeed * dt', () {
      state.press(MovementDirection.down);
      final next = stepFromCentre(0.5);
      expect(next.x, 400);
      expect(next.y, closeTo(225 + state.walkSpeed * 0.5, 1e-9));
    });

    test('A moves left by walkSpeed * dt', () {
      state.press(MovementDirection.left);
      final next = stepFromCentre(0.5);
      expect(next.x, closeTo(400 - state.walkSpeed * 0.5, 1e-9));
      expect(next.y, 225);
    });

    test('D moves right by walkSpeed * dt', () {
      state.press(MovementDirection.right);
      final next = stepFromCentre(0.5);
      expect(next.x, closeTo(400 + state.walkSpeed * 0.5, 1e-9));
      expect(next.y, 225);
    });

    test('opposite keys cancel out', () {
      state
        ..press(MovementDirection.up)
        ..press(MovementDirection.down);
      expect(stepFromCentre(1), (x: 400.0, y: 225.0));
      expect(state.motionState, KidMotionState.idle);

      state
        ..clearKeyboard()
        ..press(MovementDirection.left)
        ..press(MovementDirection.right);
      expect(stepFromCentre(1), (x: 400.0, y: 225.0));
    });

    test('three keys resolve to the uncancelled direction', () {
      state
        ..press(MovementDirection.left)
        ..press(MovementDirection.right)
        ..press(MovementDirection.up);
      expect(state.direction, (x: 0.0, y: -1.0));
    });

    test('diagonal movement is not faster than straight movement', () {
      state
        ..press(MovementDirection.up)
        ..press(MovementDirection.right);
      final next = stepFromCentre(0.1);
      final dx = next.x - 400;
      final dy = next.y - 225;
      expect(dx * dx + dy * dy, closeTo(17.0 * 17.0, 1e-6));
    });
  });

  group('frame-rate independence', () {
    const bounds = (width: 2000.0, height: 2000.0);
    const size = (width: 60.0, height: 100.0);

    ({double x, double y}) simulate(int fps, double seconds) {
      var p = (x: 500.0, y: 500.0);
      final frames = (fps * seconds).round();
      for (var i = 0; i < frames; i++) {
        p = state.step(x: p.x, y: p.y, dt: 1 / fps, bounds: bounds, size: size);
      }
      return p;
    }

    test('covers the same distance at 30, 60 and 144 fps', () {
      state
        ..press(MovementDirection.right)
        ..press(MovementDirection.down);
      final at30 = simulate(30, 2);
      final at60 = simulate(60, 2);
      final at144 = simulate(144, 2);
      expect(at60.x, closeTo(at30.x, 1e-6));
      expect(at60.y, closeTo(at30.y, 1e-6));
      expect(at144.x, closeTo(at30.x, 1e-6));
      expect(at144.y, closeTo(at30.y, 1e-6));
    });

    test('also holds when walls are present but not in the way', () {
      final walls = WallMap(const [WallRect(1800, 1800, 50, 50)]);
      state.press(MovementDirection.left);
      var a = (x: 1000.0, y: 500.0);
      for (var i = 0; i < 60; i++) {
        a = state.step(
          x: a.x,
          y: a.y,
          dt: 1 / 60,
          bounds: bounds,
          size: size,
          walls: walls,
        );
      }
      expect(a.x, closeTo(1000 - state.walkSpeed, 1e-6));
      expect(a.y, 500);
    });
  });

  group('wall collision', () {
    const bounds = (width: 800.0, height: 600.0);
    const size = (width: 60.0, height: 100.0);
    const box = (width: 40.0, height: 40.0);

    ({double x, double y}) step(
      ({double x, double y}) from,
      WallMap walls, {
      double dt = 1 / 60,
    }) => state.step(
      x: from.x,
      y: from.y,
      dt: dt,
      bounds: bounds,
      size: size,
      walls: walls,
      collisionSize: box,
    );

    ({double x, double y}) run(
      ({double x, double y}) from,
      WallMap walls,
      int frames,
    ) {
      var p = from;
      for (var i = 0; i < frames; i++) {
        p = step(p, walls);
        expect(
          walls.overlaps(p.x, p.y, box.width / 2, box.height / 2),
          isFalse,
          reason: 'frame $i at $p overlaps a wall',
        );
      }
      return p;
    }

    // Vertical wall at x = 400..420.
    final rightWall = WallMap(const [WallRect(400, 0, 20, 600)]);
    // Horizontal wall at y = 200..220.
    final ceiling = WallMap(const [WallRect(0, 200, 800, 20)]);

    test('blocks moving right and stops flush', () {
      state.press(MovementDirection.right);
      final p = run((x: 300.0, y: 300.0), rightWall, 120);
      expect(p.x, closeTo(380, 1e-9));
      expect(p.y, 300);
    });

    test('blocks moving left, up and down', () {
      state.press(MovementDirection.left);
      expect(run((x: 500.0, y: 300.0), rightWall, 120).x, closeTo(440, 1e-9));

      state
        ..clearKeyboard()
        ..press(MovementDirection.up);
      expect(run((x: 300.0, y: 300.0), ceiling, 120).y, closeTo(240, 1e-9));

      state
        ..clearKeyboard()
        ..press(MovementDirection.down);
      expect(run((x: 300.0, y: 100.0), ceiling, 120).y, closeTo(180, 1e-9));
    });

    test('does not tunnel through a wall on a long frame', () {
      state
        ..press(MovementDirection.right)
        ..setSprinting(true);
      final p = step((x: 300.0, y: 300.0), rightWall, dt: 5);
      expect(p.x, closeTo(380, 1e-9));
    });

    test('slides along a wall when moving diagonally into it', () {
      state
        ..press(MovementDirection.right)
        ..press(MovementDirection.down);
      final start = (x: 380.0, y: 300.0); // already touching the wall
      final p = step(start, rightWall, dt: 0.5);
      expect(p.x, closeTo(380, 1e-9));
      expect(p.y, greaterThan(start.y));
    });

    test('can still move perpendicular to a wall it is touching', () {
      state.press(MovementDirection.up);
      final p = step((x: 380.0, y: 300.0), rightWall, dt: 0.5);
      expect(p.x, 380);
      expect(p.y, closeTo(300 - state.walkSpeed * 0.5, 1e-9));
    });

    test('can move away from a wall it is touching', () {
      state.press(MovementDirection.left);
      final p = step((x: 380.0, y: 300.0), rightWall);
      expect(p.x, lessThan(380));
    });

    test('stops in an inside corner', () {
      final corner = WallMap(const [
        WallRect(400, 0, 20, 600),
        WallRect(0, 200, 800, 20),
      ]);
      state
        ..press(MovementDirection.right)
        ..press(MovementDirection.up);
      final p = run((x: 300.0, y: 350.0), corner, 240);
      expect(p.x, closeTo(380, 1e-9));
      expect(p.y, closeTo(240, 1e-9));
    });

    test('slides past an outside corner instead of snagging', () {
      // A block whose bottom-left corner is at (400, 200).
      final block = WallMap(const [WallRect(400, 100, 100, 100)]);
      state
        ..press(MovementDirection.right)
        ..press(MovementDirection.up);
      // Below and left of the corner, heading up-right past it.
      final under = run((x: 370.0, y: 230.0), block, 60);
      expect(under.y, closeTo(220, 1e-9)); // resting against the block's bottom
      expect(under.x, greaterThan(450)); // still sliding right underneath it

      // Once clear of the block's far edge the Kid moves up again.
      final past = run(under, block, 60);
      expect(past.x, greaterThan(520));
      expect(past.y, lessThan(220));
    });

    test('fits through a gap exactly as wide as the collision box', () {
      final gap = WallMap(const [
        WallRect(0, 200, 380, 20),
        WallRect(420, 200, 380, 20),
      ]);
      state.press(MovementDirection.up);
      final p = run((x: 400.0, y: 300.0), gap, 120);
      expect(p.y, lessThan(150));
    });

    test('a player that starts inside a wall is pushed out', () {
      final p = step((x: 395.0, y: 300.0), rightWall);
      expect(rightWall.overlaps(p.x, p.y, 20, 20), isFalse);
    });

    test('world bounds still apply alongside walls', () {
      state
        ..press(MovementDirection.left)
        ..press(MovementDirection.up);
      final p = run((x: 100.0, y: 100.0), rightWall, 300);
      expect(p.x, size.width / 2);
      expect(p.y, size.height / 2);
    });

    test('collision uses collisionSize, not the sprite size', () {
      state.press(MovementDirection.right);
      final p = run((x: 300.0, y: 300.0), rightWall, 120);
      // Half of the 40px box, not half of the 60px sprite.
      expect(400 - p.x, closeTo(20, 1e-9));
    });
  });

  group('regressions', () {
    // B7: an idle character outside the world (for example after the game
    // area shrank) was never brought back inside.
    test('an idle player outside the world is brought back inside', () {
      final next = state.step(
        x: 750,
        y: 550,
        dt: 1 / 60,
        bounds: (width: 400, height: 300),
        size: (width: 60, height: 100),
      );
      expect(next, (x: 370.0, y: 250.0));
    });
  });
}
