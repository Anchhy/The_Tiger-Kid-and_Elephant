import 'package:flutter_test/flutter_test.dart';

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
}
