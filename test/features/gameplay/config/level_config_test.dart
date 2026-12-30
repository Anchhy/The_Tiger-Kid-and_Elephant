import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';

import '../maze_test_assets.dart';

void main() {
  test('River Crossing has a closed perimeter and reachable bridge gates', () {
    final level = riverCrossingLevel;
    level.validateMaze();
    final grid = level.buildTypedGrid();
    expect(grid[1][1], MazeTileType.kidSpawn);
    expect(grid[3][7], MazeTileType.tigerSpawn);
    expect(grid[7][7], MazeTileType.elephantGoal);
    for (final gate in level.puzzleGates) {
      expect(
        grid[gate.location.row][gate.location.col],
        MazeTileType.puzzleGate,
      );
      for (final cell in gate.tilesToReveal) {
        final expected = cell == level.elephantGoal
            ? MazeTileType.elephantGoal
            : cell == level.minorBranchRewardCoord
            ? MazeTileType.minorBranchBonus
            : MazeTileType.hiddenPath;
        expect(grid[cell.row][cell.col], expected);
      }
    }
  });

  test('Jungle Trail has a closed perimeter and reachable gates', () {
    final level = testLevel(thirdLevelId);
    level.validateMaze();
    final grid = level.buildTypedGrid();
    expect(level.levelNameEn, 'Jungle Trail');
    expect(grid[1][1], MazeTileType.kidSpawn);
    expect(grid[3][7], MazeTileType.tigerSpawn);
    expect(grid[7][7], MazeTileType.elephantGoal);
    for (final gate in level.puzzleGates) {
      expect(
        grid[gate.location.row][gate.location.col],
        MazeTileType.puzzleGate,
      );
      for (final cell in gate.tilesToReveal) {
        final expected = cell == level.elephantGoal
            ? MazeTileType.elephantGoal
            : cell == level.minorBranchRewardCoord
            ? MazeTileType.minorBranchBonus
            : MazeTileType.hiddenPath;
        expect(grid[cell.row][cell.col], expected);
      }
    }
  });

  test(
    'Ancient Temple has a closed perimeter, reachable gates, and two tigers',
    () {
      final level = testLevel(fourthLevelId);
      level.validateMaze();
      final grid = level.buildTypedGrid();
      expect(level.levelNameEn, 'Ancient Temple');
      expect(level.tigers, hasLength(2));
      expect(grid[1][1], MazeTileType.kidSpawn);
      expect(grid[3][2], MazeTileType.tigerSpawn);
      expect(grid[7][7], MazeTileType.elephantGoal);
      for (final gate in level.puzzleGates) {
        expect(
          grid[gate.location.row][gate.location.col],
          MazeTileType.puzzleGate,
        );
        for (final cell in gate.tilesToReveal) {
          final expected = cell == level.elephantGoal
              ? MazeTileType.elephantGoal
              : cell == level.minorBranchRewardCoord
              ? MazeTileType.minorBranchBonus
              : MazeTileType.hiddenPath;
          expect(grid[cell.row][cell.col], expected);
        }
      }
    },
  );

  test(
    'Elephant Sanctuary has a closed perimeter, reachable gates, and two tigers',
    () {
      final level = testLevel(fifthLevelId);
      level.validateMaze();
      final grid = level.buildTypedGrid();
      expect(level.levelNameEn, 'Elephant Sanctuary');
      expect(level.tigers, hasLength(2));
      expect(grid[1][7], MazeTileType.kidSpawn);
      expect(grid[3][6], MazeTileType.tigerSpawn);
      expect(grid[7][7], MazeTileType.elephantGoal);
      for (final gate in level.puzzleGates) {
        expect(
          grid[gate.location.row][gate.location.col],
          MazeTileType.puzzleGate,
        );
        for (final cell in gate.tilesToReveal) {
          final expected = cell == level.elephantGoal
              ? MazeTileType.elephantGoal
              : cell == level.minorBranchRewardCoord
              ? MazeTileType.minorBranchBonus
              : MazeTileType.hiddenPath;
          expect(grid[cell.row][cell.col], expected);
        }
      }
    },
  );

  group('Level 1 Config Validation', () {
    test('Builds typed grid matching 9x9 bounds', () {
      final grid = villageTrailLevel.buildTypedGrid();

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
      final grid = villageTrailLevel.buildTypedGrid();

      // GridCoord(1, 4) is set to be revealed by Gate G1
      expect(grid[1][4], equals(MazeTileType.hiddenPath));
    });
  });
}
