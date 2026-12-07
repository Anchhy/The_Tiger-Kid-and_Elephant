import 'dart:math' as math;

import '../collision/wall_map.dart';

/// The four directions supported by the Kid's keyboard/touch controls.
enum MovementDirection { up, down, left, right }

/// Which sprite the Kid should display for the current movement input.
enum KidMotionState { idle, walking, running }

/// Holds player input and resolves it into movement.
///
/// This class intentionally has no Flutter or Flame dependencies so the
/// movement rules can be unit tested on their own.
class MovementState {
  MovementState({
    this.walkSpeed = 170,
    this.sprintSpeed = 320,
    this.dragDeadZone = 12,
  }) : assert(
         sprintSpeed >= walkSpeed,
         'sprintSpeed must be at least walkSpeed',
       );

  final double walkSpeed;
  final double sprintSpeed;
  final double dragDeadZone;

  final Set<MovementDirection> _pressed = <MovementDirection>{};
  bool _sprinting = false;
  double _dragX = 0;
  double _dragY = 0;

  Set<MovementDirection> get pressedDirections =>
      Set<MovementDirection>.unmodifiable(_pressed);

  bool get isSprinting => _sprinting;

  bool get hasDrag => _dragX != 0 || _dragY != 0;

  void press(MovementDirection direction) => _pressed.add(direction);

  void release(MovementDirection direction) => _pressed.remove(direction);

  void clearKeyboard() => _pressed.clear();

  void setSprinting(bool value) => _sprinting = value;

  void clearDrag() {
    _dragX = 0;
    _dragY = 0;
  }

  void clear() {
    clearKeyboard();
    clearDrag();
    _sprinting = false;
  }

  /// Converts a drag delta into a four-direction input.
  ///
  /// Small movements below [dragDeadZone] are ignored so a tap does not
  /// accidentally nudge the player.
  void setDragDelta(double dx, double dy) {
    if (math.sqrt(dx * dx + dy * dy) < dragDeadZone) {
      clearDrag();
      return;
    }
    if (dx.abs() >= dy.abs()) {
      _dragX = dx > 0 ? 1 : -1;
      _dragY = 0;
    } else {
      _dragX = 0;
      _dragY = dy > 0 ? 1 : -1;
    }
  }

  /// The resolved, normalized movement direction.
  ///
  /// Keyboard input takes priority over drag input so the two sources never
  /// fight over the player.
  ({double x, double y}) get direction {
    if (_pressed.isNotEmpty) {
      var x = 0.0;
      var y = 0.0;
      for (final direction in _pressed) {
        switch (direction) {
          case MovementDirection.up:
            y -= 1;
          case MovementDirection.down:
            y += 1;
          case MovementDirection.left:
            x -= 1;
          case MovementDirection.right:
            x += 1;
        }
      }
      final length = math.sqrt(x * x + y * y);
      if (length > 0) {
        return (x: x / length, y: y / length);
      }
    }
    if (hasDrag) {
      return (x: _dragX, y: _dragY);
    }
    return (x: 0, y: 0);
  }

  KidMotionState get motionState {
    final current = direction;
    if (current.x == 0 && current.y == 0) {
      return KidMotionState.idle;
    }
    return _sprinting ? KidMotionState.running : KidMotionState.walking;
  }

  /// Returns the next player position after applying input for [dt] seconds.
  ///
  /// [size] is the player's rendered size and [bounds] is the playable area.
  /// The result keeps the whole sprite inside the bounds.
  ///
  /// When [walls] is given, the player's [collisionSize] box (defaulting to
  /// [size]) is kept out of every wall: movement stops flush against walls,
  /// slides along them when moving diagonally, and a box that starts inside a
  /// wall is pushed out.
  ({double x, double y}) step({
    required double x,
    required double y,
    required double dt,
    required ({double width, double height}) bounds,
    required ({double width, double height}) size,
    WallMap? walls,
    ({double width, double height})? collisionSize,
  }) {
    final current = direction;
    final hasWalls = walls != null && !walls.isEmpty;
    if (current.x == 0 && current.y == 0 && !hasWalls) {
      return (x: x, y: y);
    }

    final speed = _sprinting ? sprintSpeed : walkSpeed;
    final halfWidth = size.width / 2;
    final halfHeight = size.height / 2;
    double clampX(double value) =>
        _clamp(value, halfWidth, bounds.width - halfWidth);
    double clampY(double value) =>
        _clamp(value, halfHeight, bounds.height - halfHeight);

    if (!hasWalls) {
      return (
        x: clampX(x + current.x * speed * dt),
        y: clampY(y + current.y * speed * dt),
      );
    }

    final box = collisionSize ?? size;
    final boxHalfWidth = box.width / 2;
    final boxHalfHeight = box.height / 2;

    // Never start a step inside a wall.
    final start = walls.pushOut(x, y, boxHalfWidth, boxHalfHeight);

    // Resolve X first, then Y from the new X, so a blocked axis does not stop
    // the other one (sliding along walls).
    final targetX = clampX(start.x + current.x * speed * dt);
    final nextX = walls.sweepX(
      start.x,
      start.y,
      targetX - start.x,
      boxHalfWidth,
      boxHalfHeight,
    );
    final targetY = clampY(start.y + current.y * speed * dt);
    final nextY = walls.sweepY(
      nextX,
      start.y,
      targetY - start.y,
      boxHalfWidth,
      boxHalfHeight,
    );
    return (x: nextX, y: nextY);
  }
}

double _clamp(double value, double min, double max) {
  if (min > max) {
    return (min + max) / 2;
  }
  if (value < min) {
    return min;
  }
  if (value > max) {
    return max;
  }
  return value;
}
