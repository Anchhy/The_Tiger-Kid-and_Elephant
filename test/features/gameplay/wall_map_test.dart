import 'package:flutter_test/flutter_test.dart';

import 'package:tiger_kid_elephant/features/gameplay/collision/wall_map.dart';

void main() {
  // A 20x100 wall standing at x = 100..120, y = 100..200.
  final pillar = WallMap(const [WallRect(100, 100, 20, 100)]);
  const half = 10.0; // 20x20 player box.

  group('WallRect', () {
    const wall = WallRect(0, 0, 10, 10);

    test('exposes right and bottom edges', () {
      expect(wall.right, 10);
      expect(wall.bottom, 10);
    });

    test('a box touching an edge does not overlap', () {
      expect(wall.overlapsBox(15, 5, 5, 5), isFalse);
      expect(wall.overlapsBox(5, -5, 5, 5), isFalse);
    });

    test('a box crossing an edge overlaps', () {
      expect(wall.overlapsBox(14, 5, 5, 5), isTrue);
    });
  });

  group('WallMap.fromGrid', () {
    test('merges horizontal runs of wall cells', () {
      final map = WallMap.fromGrid(const ['###', '#.#', '...'], tileSize: 10);

      expect(map.walls, const [
        WallRect(0, 0, 30, 10),
        WallRect(0, 10, 10, 10),
        WallRect(20, 10, 10, 10),
      ]);
    });

    test('honours origin and a custom wall character', () {
      final map = WallMap.fromGrid(
        const ['.X'],
        tileSize: 32,
        wallChar: 'X',
        originX: 5,
        originY: 7,
      );
      expect(map.walls, const [WallRect(37, 7, 32, 32)]);
    });

    test('an all-floor grid is empty', () {
      expect(WallMap.fromGrid(const ['...'], tileSize: 10).isEmpty, isTrue);
    });
  });

  group('sweep', () {
    test('stops flush against a wall moving right', () {
      expect(pillar.sweepX(50, 150, 100, half, half), 90);
    });

    test('stops flush against a wall moving left', () {
      expect(pillar.sweepX(170, 150, -100, half, half), 130);
    });

    test('stops flush against a wall moving down and up', () {
      expect(pillar.sweepY(110, 50, 100, half, half), 90);
      expect(pillar.sweepY(110, 250, -100, half, half), 210);
    });

    test('does not tunnel through a thin wall on a huge step', () {
      expect(pillar.sweepX(50, 150, 10000, half, half), 90);
    });

    test('lets the player move away from a wall it touches', () {
      expect(pillar.sweepX(90, 150, -5, half, half), 85);
    });

    test('ignores walls that are not in the path', () {
      // Above the pillar: the box's bottom (y + 10 = 90) is clear of its top.
      expect(pillar.sweepX(50, 80, 100, half, half), 150);
    });
  });

  group('pushOut', () {
    test('leaves a box that is clear of walls untouched', () {
      final p = pillar.pushOut(50, 150, half, half);
      expect(p.x, 50);
      expect(p.y, 150);
    });

    test('pushes along the shortest axis', () {
      // Overlapping the pillar's left edge by 4px.
      final p = pillar.pushOut(94, 150, half, half);
      expect(p.x, 90);
      expect(p.y, 150);
      expect(pillar.overlaps(p.x, p.y, half, half), isFalse);
    });

    test('escapes a corner pocket between two walls', () {
      final map = WallMap(const [
        WallRect(0, 0, 100, 20), // ceiling
        WallRect(0, 0, 20, 100), // left wall
      ]);
      final p = map.pushOut(25, 25, half, half);
      expect(map.overlaps(p.x, p.y, half, half), isFalse);
    });
  });

  group('hasLineOfSight', () {
    test('is clear when no wall is in the way', () {
      expect(pillar.hasLineOfSight(50, 50, 300, 50), isTrue);
      expect(WallMap.empty.hasLineOfSight(0, 0, 999, 999), isTrue);
    });

    test('is blocked by a wall across the segment', () {
      expect(pillar.hasLineOfSight(50, 150, 300, 150), isFalse);
      expect(pillar.hasLineOfSight(110, 50, 110, 300), isFalse);
      expect(pillar.hasLineOfSight(50, 120, 200, 180), isFalse);
    });

    test('is clear when the segment stops short of the wall', () {
      expect(pillar.hasLineOfSight(50, 150, 99, 150), isTrue);
    });

    test('a segment grazing a wall edge is clear', () {
      expect(pillar.hasLineOfSight(100, 50, 100, 300), isTrue);
      expect(pillar.hasLineOfSight(50, 100, 300, 100), isTrue);
    });

    test('a zero-length segment outside walls is clear', () {
      expect(pillar.hasLineOfSight(50, 50, 50, 50), isTrue);
    });
  });
}
