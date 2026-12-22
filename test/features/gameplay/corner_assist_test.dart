import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/collision/move_resolver.dart';
import 'package:tiger_kid_elephant/features/gameplay/collision/wall_map.dart';
import 'package:tiger_kid_elephant/features/gameplay/movement/movement_state.dart';

const _tile = 100.0;
const _box = (width: 40.0, height: 80.0);
const _bounds = (width: 500.0, height: 500.0);

// A vertical corridor (column 1) with a side opening to the right on row 2.
//   #####
//   #.###
//   #...#
//   #.###
//   #####
final _walls = WallMap.fromGrid([
  '#####',
  '#.###',
  '#...#',
  '#.###',
  '#####',
], tileSize: _tile);

({double x, double y}) _move(
  double x,
  double y,
  double dx, {
  double assist = 30,
}) => moveWithCollision(
  x: x,
  y: y,
  dx: dx,
  dy: 0,
  bounds: _bounds,
  size: _box,
  walls: _walls,
  collisionSize: _box,
  cornerAssist: assist,
);

void main() {
  // Row 2 spans y 200..300; an 80-tall box fits with its centre in 240..260.
  test(
    'pushing into a side corridor slightly too high nudges the box down',
    () {
      final next = _move(180, 225, 5);
      expect(next.x, 180);
      expect(next.y, 230);
    },
  );

  test('the nudge stops once the box lines up, then it walks in', () {
    var at = (x: 180.0, y: 225.0);
    for (var i = 0; i < 10; i++) {
      at = _move(at.x, at.y, 5);
    }
    expect(at.y, 240);
    expect(at.x, greaterThan(180));
    expect(_walls.overlaps(at.x, at.y, 20, 40), isFalse);
  });

  test('an opening further than the assist distance is not used', () {
    final next = _move(180, 180, 5);
    expect(next, (x: 180.0, y: 180.0));
  });

  test('no nudge when pushing into a dead end', () {
    // At the far end of the side corridor, the right wall is solid.
    final next = _move(380, 245, 5);
    expect(next, (x: 380.0, y: 245.0));
  });

  test('turned off by default', () {
    final next = _move(180, 225, 5, assist: 0);
    expect(next, (x: 180.0, y: 225.0));
  });

  test('diagonal input slides along walls without assist', () {
    final next = moveWithCollision(
      x: 180,
      y: 225,
      dx: 5,
      dy: -5,
      bounds: _bounds,
      size: _box,
      walls: _walls,
      collisionSize: _box,
      cornerAssist: 30,
    );
    expect(next.x, 180);
    expect(next.y, 220);
  });

  test('MovementState passes its corner assist to the resolver', () {
    final movement = MovementState(cornerAssist: 30)
      ..press(MovementDirection.right);
    final next = movement.step(
      x: 180,
      y: 225,
      dt: 0.02,
      bounds: _bounds,
      size: _box,
      walls: _walls,
      collisionSize: _box,
    );
    expect(next.y, greaterThan(225));
  });
}
