/// Axis-aligned wall geometry and collision resolution for the maze.
///
/// Like [MovementState], this file has no Flutter or Flame dependencies so the
/// collision rules can be unit tested on their own. Positions passed to the
/// resolution methods are the *centre* of the player's collision box, matching
/// the Kid's `Anchor.center`.
library;

/// Small tolerance so floating-point error never lets a box that is exactly
/// touching a wall count as "inside" it (which would otherwise block sliding).
const double _epsilon = 1e-6;

/// One solid, axis-aligned rectangle the player cannot enter.
class WallRect {
  const WallRect(this.left, this.top, this.width, this.height)
    : assert(width > 0, 'width must be positive'),
      assert(height > 0, 'height must be positive');

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;

  /// Whether a box centred at ([x], [y]) with the given half extents overlaps
  /// this wall. Boxes that only touch an edge do not overlap.
  bool overlapsBox(double x, double y, double halfWidth, double halfHeight) {
    return x + halfWidth > left + _epsilon &&
        x - halfWidth < right - _epsilon &&
        y + halfHeight > top + _epsilon &&
        y - halfHeight < bottom - _epsilon;
  }

  @override
  bool operator ==(Object other) =>
      other is WallRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'WallRect($left, $top, $width, $height)';
}

/// The set of walls in a level.
///
/// Movement is resolved one axis at a time (X then Y) with a swept test, which
/// gives three useful properties:
///  * the player stops flush against a wall instead of passing through it,
///    however large `dt` is (no tunnelling on frame spikes);
///  * moving diagonally into a wall keeps the component parallel to the wall,
///    so the player slides along it;
///  * a box that is already overlapping a wall is pushed out instead of
///    getting stuck.
class WallMap {
  WallMap(Iterable<WallRect> walls)
    : walls = List<WallRect>.unmodifiable(walls);

  /// A map with no walls; movement is unaffected.
  static final WallMap empty = WallMap(const <WallRect>[]);

  /// Builds walls from an ASCII grid, one string per row.
  ///
  /// Every [wallChar] cell becomes solid; any other character is open floor.
  /// Consecutive wall cells in a row are merged into one rectangle to keep
  /// the wall list short. This is the intended hand-off format for M1's maze
  /// layouts until a richer level format exists.
  factory WallMap.fromGrid(
    List<String> rows, {
    required double tileSize,
    String wallChar = '#',
    double originX = 0,
    double originY = 0,
  }) {
    assert(tileSize > 0, 'tileSize must be positive');
    assert(wallChar.length == 1, 'wallChar must be a single character');

    final walls = <WallRect>[];
    for (var row = 0; row < rows.length; row++) {
      final line = rows[row];
      var col = 0;
      while (col < line.length) {
        if (line[col] != wallChar) {
          col++;
          continue;
        }
        final start = col;
        while (col < line.length && line[col] == wallChar) {
          col++;
        }
        walls.add(
          WallRect(
            originX + start * tileSize,
            originY + row * tileSize,
            (col - start) * tileSize,
            tileSize,
          ),
        );
      }
    }
    return WallMap(walls);
  }

  final List<WallRect> walls;

  bool get isEmpty => walls.isEmpty;

  /// Whether a box centred at ([x], [y]) overlaps any wall.
  bool overlaps(double x, double y, double halfWidth, double halfHeight) {
    for (final wall in walls) {
      if (wall.overlapsBox(x, y, halfWidth, halfHeight)) {
        return true;
      }
    }
    return false;
  }

  /// Whether the straight segment from ([x1], [y1]) to ([x2], [y2]) is clear
  /// of every wall. Used for line-of-sight checks (e.g. the Tiger seeing the
  /// Kid). A segment that only grazes a wall's edge counts as clear.
  bool hasLineOfSight(double x1, double y1, double x2, double y2) {
    for (final wall in walls) {
      if (_segmentHitsRect(x1, y1, x2, y2, wall)) {
        return false;
      }
    }
    return true;
  }

  /// Liang–Barsky clipping: does the segment pass through the inside of
  /// [wall]?
  static bool _segmentHitsRect(
    double x1,
    double y1,
    double x2,
    double y2,
    WallRect wall,
  ) {
    final dx = x2 - x1;
    final dy = y2 - y1;
    var tMin = 0.0;
    var tMax = 1.0;
    // Each pair is (p, q) for one slab edge: left, right, top, bottom.
    final edges = <(double, double)>[
      (-dx, x1 - (wall.left + _epsilon)),
      (dx, (wall.right - _epsilon) - x1),
      (-dy, y1 - (wall.top + _epsilon)),
      (dy, (wall.bottom - _epsilon) - y1),
    ];
    for (final (p, q) in edges) {
      if (p == 0) {
        if (q < 0) {
          return false; // Parallel to and outside this slab.
        }
        continue;
      }
      final t = q / p;
      if (p < 0) {
        if (t > tMax) return false;
        if (t > tMin) tMin = t;
      } else {
        if (t < tMin) return false;
        if (t < tMax) tMax = t;
      }
    }
    return tMin < tMax;
  }

  /// Moves a box from [x] by [dx] along the X axis, stopping at the first
  /// wall in the way. Returns the resulting centre X.
  double sweepX(
    double x,
    double y,
    double dx,
    double halfWidth,
    double halfHeight,
  ) {
    if (dx == 0) {
      return x;
    }
    var target = x + dx;
    for (final wall in walls) {
      // Only walls that share some of the box's vertical span can block it.
      if (y + halfHeight <= wall.top + _epsilon ||
          y - halfHeight >= wall.bottom - _epsilon) {
        continue;
      }
      if (dx > 0) {
        final stop = wall.left - halfWidth;
        // The wall must be ahead of (or touching) the box, not behind or
        // already overlapping it, otherwise the player could never escape.
        if (x <= stop + _epsilon && target > stop) {
          target = stop;
        }
      } else {
        final stop = wall.right + halfWidth;
        if (x >= stop - _epsilon && target < stop) {
          target = stop;
        }
      }
    }
    return target;
  }

  /// Moves a box from [y] by [dy] along the Y axis, stopping at the first
  /// wall in the way. Returns the resulting centre Y.
  double sweepY(
    double x,
    double y,
    double dy,
    double halfWidth,
    double halfHeight,
  ) {
    if (dy == 0) {
      return y;
    }
    var target = y + dy;
    for (final wall in walls) {
      if (x + halfWidth <= wall.left + _epsilon ||
          x - halfWidth >= wall.right - _epsilon) {
        continue;
      }
      if (dy > 0) {
        final stop = wall.top - halfHeight;
        if (y <= stop + _epsilon && target > stop) {
          target = stop;
        }
      } else {
        final stop = wall.bottom + halfHeight;
        if (y >= stop - _epsilon && target < stop) {
          target = stop;
        }
      }
    }
    return target;
  }

  /// Pushes a box that overlaps walls out along the shortest direction.
  ///
  /// Used when the player spawns inside a wall or the walls change under
  /// them. A few passes resolve overlaps with several walls at once.
  ({double x, double y}) pushOut(
    double x,
    double y,
    double halfWidth,
    double halfHeight,
  ) {
    var cx = x;
    var cy = y;
    for (var pass = 0; pass < 4; pass++) {
      var moved = false;
      for (final wall in walls) {
        if (!wall.overlapsBox(cx, cy, halfWidth, halfHeight)) {
          continue;
        }
        final toLeft = (cx + halfWidth) - wall.left;
        final toRight = wall.right - (cx - halfWidth);
        final toTop = (cy + halfHeight) - wall.top;
        final toBottom = wall.bottom - (cy - halfHeight);
        final minX = toLeft < toRight ? -toLeft : toRight;
        final minY = toTop < toBottom ? -toTop : toBottom;
        if (minX.abs() <= minY.abs()) {
          cx += minX;
        } else {
          cy += minY;
        }
        moved = true;
      }
      if (!moved) {
        break;
      }
    }
    return (x: cx, y: cy);
  }
}
