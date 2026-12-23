import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/ai/tiger_navigator.dart';
import 'package:tiger_kid_elephant/features/gameplay/collision/wall_map.dart';

const _tile = 100.0;

// A U-shaped corridor: the direct line from the left arm to the right arm is
// blocked by the middle wall.
//   #####
//   #.#.#
//   #.#.#
//   #...#
//   #####
final _walls = WallMap.fromGrid([
  '#####',
  '#.#.#',
  '#.#.#',
  '#...#',
  '#####',
], tileSize: _tile);

GridNavigator _navigator() => GridNavigator(tileSize: _tile, rows: 5, cols: 5);

({double x, double y}) _centre(int row, int col) =>
    (x: (col + 0.5) * _tile, y: (row + 0.5) * _tile);

void main() {
  test('routes around a wall instead of heading straight for the target', () {
    final from = _centre(1, 1);
    final to = _centre(1, 3);
    final next = _navigator().nextWaypoint(
      fromX: from.x,
      fromY: from.y,
      toX: to.x,
      toY: to.y,
      walls: _walls,
    );
    expect(next, _centre(2, 1));
  });

  test('walking the route reaches the target along the corridor', () {
    final navigator = _navigator();
    var at = _centre(1, 1);
    final to = _centre(1, 3);
    final visited = <({double x, double y})>[];
    for (var i = 0; i < 10 && at != to; i++) {
      at = navigator.nextWaypoint(
        fromX: at.x,
        fromY: at.y,
        toX: to.x,
        toY: to.y,
        walls: _walls,
      );
      visited.add(at);
    }
    expect(visited, [
      _centre(2, 1),
      _centre(3, 1),
      _centre(3, 2),
      _centre(3, 3),
      _centre(2, 3),
      _centre(1, 3),
    ]);
    for (final point in visited) {
      expect(_walls.overlaps(point.x, point.y, 1, 1), isFalse);
    }
  });

  test('lines up with the corridor before turning', () {
    final centre = _centre(3, 1);
    final to = _centre(3, 3);
    // Off the row's centre line, about to turn right along row 3.
    final next = _navigator().nextWaypoint(
      fromX: centre.x,
      fromY: centre.y - 20,
      toX: to.x,
      toY: to.y,
      walls: _walls,
    );
    expect(next, (x: centre.x, y: centre.y));
  });

  test('heads straight for a target on the same tile', () {
    final from = _centre(3, 2);
    final next = _navigator().nextWaypoint(
      fromX: from.x,
      fromY: from.y,
      toX: from.x + 30,
      toY: from.y - 10,
      walls: _walls,
    );
    expect(next, (x: from.x + 30, y: from.y - 10));
  });

  test('falls back to a straight line when the target is walled off', () {
    final from = _centre(1, 1);
    final sealed = WallMap([
      ..._walls.walls,
      const WallRect(100, 300, 300, 100),
    ]);
    final to = _centre(1, 3);
    final next = _navigator().nextWaypoint(
      fromX: from.x,
      fromY: from.y,
      toX: to.x,
      toY: to.y,
      walls: sealed,
    );
    expect(next, to);
  });

  test('a new wall map (a gate opening) changes the route', () {
    final navigator = _navigator();
    final from = _centre(1, 1);
    final to = _centre(1, 3);
    final opened = WallMap.fromGrid([
      '#####',
      '#...#',
      '#.#.#',
      '#...#',
      '#####',
    ], tileSize: _tile);
    ({double x, double y}) step(WallMap walls) => navigator.nextWaypoint(
      fromX: from.x,
      fromY: from.y,
      toX: to.x,
      toY: to.y,
      walls: walls,
    );
    expect(step(_walls), _centre(2, 1));
    expect(step(opened), _centre(1, 2));
  });

  group('canReach', () {
    bool reach(WallMap walls, (int, int) from, (int, int) to) {
      final a = _centre(from.$1, from.$2);
      final b = _centre(to.$1, to.$2);
      return _navigator().canReach(
        fromX: a.x,
        fromY: a.y,
        toX: b.x,
        toY: b.y,
        walls: walls,
      );
    }

    test('is true along a corridor, even the long way round', () {
      expect(reach(_walls, (1, 1), (1, 3)), isTrue);
      expect(reach(_walls, (1, 1), (1, 1)), isTrue);
    });

    test('is false when a wall or a Tiger-only tile cuts the way', () {
      final cut = WallMap([
        ..._walls.walls,
        // A Tiger-only tile at the bottom of the U.
        const WallRect(200, 300, _tile, _tile),
      ]);
      expect(reach(cut, (1, 1), (1, 3)), isFalse);
      expect(reach(cut, (1, 1), (3, 2)), isFalse);
      expect(reach(cut, (1, 1), (3, 1)), isTrue);
    });
  });
}
