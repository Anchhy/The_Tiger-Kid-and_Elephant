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
