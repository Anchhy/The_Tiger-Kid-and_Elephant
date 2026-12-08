import 'wall_map.dart';

/// Moves a character by ([dx], [dy]) while keeping it inside the world and
/// out of walls.
///
/// This is the single movement-resolution routine shared by every character
/// (the Kid via `MovementState.step`, and the Tiger), so all of them collide
/// with the maze in exactly the same way.
///
/// * [size] is the rendered size used to keep the sprite inside [bounds].
/// * [collisionSize] (defaulting to [size]) is the box kept out of [walls].
///
/// With walls, movement stops flush against them, slides along them when
/// moving diagonally, never tunnels through on long frames, and a box that
/// starts inside a wall is pushed out first.
({double x, double y}) moveWithCollision({
  required double x,
  required double y,
  required double dx,
  required double dy,
  required ({double width, double height}) bounds,
  required ({double width, double height}) size,
  WallMap? walls,
  ({double width, double height})? collisionSize,
}) {
  final hasWalls = walls != null && !walls.isEmpty;

  // Bounds are applied even when not moving, so a character left outside the
  // world (for example after the game area shrinks) is brought back in.
  final halfWidth = size.width / 2;
  final halfHeight = size.height / 2;
  double clampX(double value) =>
      _clamp(value, halfWidth, bounds.width - halfWidth);
  double clampY(double value) =>
      _clamp(value, halfHeight, bounds.height - halfHeight);

  if (!hasWalls) {
    return (x: clampX(x + dx), y: clampY(y + dy));
  }

  final box = collisionSize ?? size;
  final boxHalfWidth = box.width / 2;
  final boxHalfHeight = box.height / 2;

  // Never start a step inside a wall.
  final start = walls.pushOut(x, y, boxHalfWidth, boxHalfHeight);

  // Resolve X first, then Y from the new X, so a blocked axis does not stop
  // the other one (sliding along walls).
  final targetX = clampX(start.x + dx);
  final nextX = walls.sweepX(
    start.x,
    start.y,
    targetX - start.x,
    boxHalfWidth,
    boxHalfHeight,
  );
  final targetY = clampY(start.y + dy);
  final nextY = walls.sweepY(
    nextX,
    start.y,
    targetY - start.y,
    boxHalfWidth,
    boxHalfHeight,
  );
  return (x: nextX, y: nextY);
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
