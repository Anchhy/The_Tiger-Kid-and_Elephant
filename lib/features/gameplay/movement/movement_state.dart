import 'dart:math' as math;

import '../collision/move_resolver.dart';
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
    this.cornerAssist = 0,
  }) : assert(
         sprintSpeed >= walkSpeed,
         'sprintSpeed must be at least walkSpeed',
       );

  final double walkSpeed;
  final double sprintSpeed;
  final double dragDeadZone;

  /// How far, in pixels, the player is nudged sideways to line up with an
  /// opening it is pushing towards. See `moveWithCollision`. Zero turns it off.
  final double cornerAssist;

  final Set<MovementDirection> _pressed = <MovementDirection>{};
  final Set<MovementDirection> _touch = <MovementDirection>{};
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

  void setTouchDirections(Iterable<MovementDirection> directions) {
    _touch
      ..clear()
      ..addAll(directions);
  }

  void setSprinting(bool value) => _sprinting = value;

  void clearDrag() {
    _dragX = 0;
    _dragY = 0;
  }

  void clear() {
    clearKeyboard();
    _touch.clear();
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
    if (_pressed.isNotEmpty || _touch.isNotEmpty) {
      var x = 0.0;
      var y = 0.0;
      // Same as iterating the union of both sets, without allocating one.
      bool held(MovementDirection d) =>
          _pressed.contains(d) || _touch.contains(d);
      if (held(MovementDirection.up)) y -= 1;
      if (held(MovementDirection.down)) y += 1;
      if (held(MovementDirection.left)) x -= 1;
      if (held(MovementDirection.right)) x += 1;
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
    final speed = _sprinting ? sprintSpeed : walkSpeed;
    return moveWithCollision(
      x: x,
      y: y,
      dx: current.x * speed * dt,
      dy: current.y * speed * dt,
      bounds: bounds,
      size: size,
      walls: walls,
      collisionSize: collisionSize,
      cornerAssist: cornerAssist,
    );
  }
}
