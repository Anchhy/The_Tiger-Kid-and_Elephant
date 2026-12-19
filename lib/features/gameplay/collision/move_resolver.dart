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
///
/// [cornerAssist] helps a character turn into a corridor: when a move along
/// one axis is blocked, but the box would fit through an opening at most
/// [cornerAssist] pixels to the side, the character slides towards that
/// opening (no faster than it was moving) instead of stopping dead. Zero, the
/// default, turns this off.
({double x, double y}) moveWithCollision({
  required double x,
  required double y,
  required double dx,
  required double dy,
  required ({double width, double height}) bounds,
  required ({double width, double height}) size,
  WallMap? walls,
  ({double width, double height})? collisionSize,
  double cornerAssist = 0,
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

  if (cornerAssist > 0 && (dx == 0) != (dy == 0)) {
    const blockedBy = 0.5;
    if (dx != 0 && (targetX - nextX).abs() > blockedBy) {
      final y = _openingNear(
        walls,
        along: nextX + dx.sign,
        across: nextY,
        reach: cornerAssist,
        horizontal: true,
        halfAlong: boxHalfWidth,
        halfAcross: boxHalfHeight,
      );
      if (y != null) {
        final shift = _towards(nextY, y, dx.abs());
        return (
          x: nextX,
          y: walls.sweepY(nextX, nextY, shift, boxHalfWidth, boxHalfHeight),
        );
      }
    } else if (dy != 0 && (targetY - nextY).abs() > blockedBy) {
      final x = _openingNear(
        walls,
        along: nextY + dy.sign,
        across: nextX,
        reach: cornerAssist,
        horizontal: false,
        halfAlong: boxHalfHeight,
        halfAcross: boxHalfWidth,
      );
      if (x != null) {
        final shift = _towards(nextX, x, dy.abs());
        return (
          x: walls.sweepX(nextX, nextY, shift, boxHalfWidth, boxHalfHeight),
          y: nextY,
        );
      }
    }
  }
  return (x: nextX, y: nextY);
}

/// The nearest cross-axis position within [reach] of [across] where the box,
/// pushed one pixel further [along] its blocked direction, would be clear of
/// every wall. Null when there is none.
double? _openingNear(
  WallMap walls, {
  required double along,
  required double across,
  required double reach,
  required bool horizontal,
  required double halfAlong,
  required double halfAcross,
}) {
  bool clear(double position) => horizontal
      ? !walls.overlaps(along, position, halfAlong, halfAcross)
      : !walls.overlaps(position, along, halfAcross, halfAlong);

  double? best;
  for (final wall in walls.walls) {
    // Only walls level with the probe can be what blocks it.
    final (start, end) = horizontal
        ? (wall.left, wall.right)
        : (wall.top, wall.bottom);
    if (along + halfAlong <= start || along - halfAlong >= end) continue;
    final (low, high) = horizontal
        ? (wall.top, wall.bottom)
        : (wall.left, wall.right);
    for (final candidate in [low - halfAcross, high + halfAcross]) {
      final distance = (candidate - across).abs();
      if (distance == 0 || distance > reach) continue;
      if (best != null && distance >= (best - across).abs()) continue;
      if (clear(candidate)) best = candidate;
    }
  }
  return best;
}

double _towards(double from, double to, double maxStep) {
  final delta = to - from;
  return delta.abs() <= maxStep ? delta : maxStep * delta.sign;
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
