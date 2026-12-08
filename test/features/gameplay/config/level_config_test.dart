import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';

void main() {
  group('Level 1 Config Validation', () {
    test('Builds typed grid matching 9x9 bounds', () {
      final grid = level1VillageTrailConfig.buildTypedGrid();

      expect(grid.length, equals(9));
      for (final row in grid) {
        expect(row.length, equals(9));
      }

      // Spot check specific known tiles from ASCII config
      expect(grid[1][1], equals(MazeTileType.kidSpawn));
      expect(grid[7][4], equals(MazeTileType.elephantGoal));
      expect(grid[0][0], equals(MazeTileType.wall));
      expect(grid[1][3], equals(MazeTileType.puzzleGate));
    });

    test('Tiles to reveal are correctly marked as hiddenPath initially', () {
      final grid = level1VillageTrailConfig.buildTypedGrid();

      // GridCoord(1, 4) is set to be revealed by Gate G1
      expect(grid[1][4], equals(MazeTileType.hiddenPath));
    });
  });
}
