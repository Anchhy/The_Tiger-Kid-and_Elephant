import '../collision/wall_map.dart';

/// Chooses where the Tiger should head next on its way to a destination.
///
/// This is the integration point for maze navigation. The Tiger asks its
/// navigator for the next point to walk towards every frame, so a pathfinding
/// implementation only has to return the next corner of its path.
///
/// TODO(maze-navigation): once M1 delivers the maze layout, provide a
/// grid/graph pathfinding implementation of this interface and pass it to
/// `TigerBrain(navigator: ...)`. No other Tiger code needs to change.
abstract interface class TigerNavigator {
  /// The point to move towards next when travelling from ([fromX], [fromY])
  /// to ([toX], [toY]) through [walls].
  ({double x, double y}) nextWaypoint({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required WallMap walls,
  });
}

/// A navigator that also knows whether a destination can be reached at all.
///
/// The Tiger uses this to ignore a Kid it can see but cannot get to (for
/// example across a Tiger-only safe tile), instead of pressing against the
/// wall in front of the Kid.
abstract interface class RouteAwareNavigator implements TigerNavigator {
  /// Whether a route through [walls] leads from ([fromX], [fromY]) to
  /// ([toX], [toY]).
  bool canReach({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required WallMap walls,
  });
}

/// Placeholder navigator: heads straight for the destination.
///
/// Wall collision still applies, so the Tiger slides along walls rather than
/// passing through them, but it cannot find a way around a long wall or out of
/// a dead end. Replace it with a pathfinding navigator for real mazes.
class DirectNavigator implements TigerNavigator {
  const DirectNavigator();

  @override
  ({double x, double y}) nextWaypoint({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required WallMap walls,
  }) => (x: toX, y: toY);
}

/// Maze navigator: finds the shortest route along the maze's corridors.
///
/// The maze is a grid of square tiles. A tile counts as blocked when any wall
/// covers its centre, so solid walls, locked bridges and Tiger-only safe tiles
/// all keep the Tiger out. The Tiger walks tile centre to tile centre and
/// lines up with the corridor before it turns, so it does not grind along
/// walls or get stuck behind a corner the way [DirectNavigator] does.
///
/// The grid is rebuilt only when a different [WallMap] is passed in (the game
/// creates a new map whenever a gate opens), and the last route is reused
/// while the Tiger stays on the same tile heading to the same tile.
class GridNavigator implements RouteAwareNavigator {
  GridNavigator({
    required this.tileSize,
    required this.rows,
    required this.cols,
    this.alignTolerance = 3,
  }) : assert(tileSize > 0, 'tileSize must be positive');

  final double tileSize;
  final int rows;
  final int cols;

  /// How far off a corridor's centre line the Tiger may be before it lines up
  /// with it again.
  final double alignTolerance;

  WallMap? _gridWalls;
  List<bool> _blocked = const [];
  int? _routeFrom;
  int? _routeTo;
  int? _routeNext;

  @override
  ({double x, double y}) nextWaypoint({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required WallMap walls,
  }) {
    final from = _cellAt(fromX, fromY);
    final to = _cellAt(toX, toY);
    if (from == null || to == null || from == to) return (x: toX, y: toY);

    final next = _route(from, to, walls);
    if (next == null) return (x: toX, y: toY);

    final here = _centre(from);
    final ahead = _centre(next);
    // Line up with the corridor first, so the turn does not clip a corner.
    if (next ~/ cols == from ~/ cols) {
      if ((fromY - here.y).abs() > alignTolerance) return (x: fromX, y: here.y);
    } else if ((fromX - here.x).abs() > alignTolerance) {
      return (x: here.x, y: fromY);
    }
    return ahead;
  }

  /// Off-grid points and points on the Tiger's own tile count as reachable.
  @override
  bool canReach({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required WallMap walls,
  }) {
    final from = _cellAt(fromX, fromY);
    final to = _cellAt(toX, toY);
    if (from == null || to == null || from == to) return true;
    return _route(from, to, walls) != null;
  }

  /// The tile after [from] on a shortest route to [to], reusing the last
  /// search when nothing changed.
  int? _route(int from, int to, WallMap walls) {
    if (!identical(walls, _gridWalls)) _rebuild(walls);
    if (_routeFrom == from && _routeTo == to) return _routeNext;
    _routeFrom = from;
    _routeTo = to;
    return _routeNext = _firstStep(from, to);
  }

  int? _cellAt(double x, double y) {
    final col = (x / tileSize).floor();
    final row = (y / tileSize).floor();
    if (row < 0 || row >= rows || col < 0 || col >= cols) return null;
    return row * cols + col;
  }

  ({double x, double y}) _centre(int cell) =>
      (x: (cell % cols + 0.5) * tileSize, y: (cell ~/ cols + 0.5) * tileSize);

  void _rebuild(WallMap walls) {
    _gridWalls = walls;
    _blocked = [
      for (var cell = 0; cell < rows * cols; cell++)
        walls.overlaps(_centre(cell).x, _centre(cell).y, 1, 1),
    ];
    _routeFrom = _routeTo = _routeNext = null;
  }

  /// Breadth-first search from [to] back towards [from]; returns the tile
  /// after [from] on a shortest route, or null if [to] cannot be reached.
  int? _firstStep(int from, int to) {
    if (_blocked[to]) return null;
    final parent = List<int>.filled(rows * cols, -1);
    parent[to] = to;
    final queue = <int>[to];
    for (var head = 0; head < queue.length; head++) {
      final cell = queue[head];
      final row = cell ~/ cols;
      final col = cell % cols;
      for (final (r, c) in [
        (row - 1, col),
        (row + 1, col),
        (row, col - 1),
        (row, col + 1),
      ]) {
        if (r < 0 || r >= rows || c < 0 || c >= cols) continue;
        final next = r * cols + c;
        if (parent[next] != -1) continue;
        parent[next] = cell;
        // The Tiger's own tile may be blocked (it can stand on a wall edge);
        // reach it, but never route through other blocked tiles.
        if (next == from) return cell;
        if (!_blocked[next]) queue.add(next);
      }
    }
    return null;
  }
}
