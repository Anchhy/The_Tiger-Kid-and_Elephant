import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Maze Configuration Validation', () {
    test('Level 1 maze is fully solvable', () {
      final file = File('assets/data/levels/level_01.json');
      final jsonString = file.readAsStringSync();
      final mapData = jsonDecode(jsonString);

      final cols = mapData['dimensions']['columns'] as int;
      final rows = mapData['dimensions']['rows'] as int;
      final spawn = mapData['spawnPoint'];
      final goal = mapData['goal'];
      final walls = mapData['walls'] as List;

      // 1. Create a 2D grid initialized to false (walkable)
      List<List<bool>> grid = List.generate(
        cols,
        (_) => List.generate(rows, (_) => false),
      );

      // 2. Populate the walls in the grid (true = blocked)
      for (var w in walls) {
        int wx = w['x'];
        int wy = w['y'];
        int width = w['width'];
        int height = w['height'];

        for (int x = wx; x < wx + width; x++) {
          for (int y = wy; y < wy + height; y++) {
            if (x >= 0 && x < cols && y >= 0 && y < rows) {
              grid[x][y] = true;
            }
          }
        }
      }

      // 3. Ensure spawn and goal aren't inside walls
      int startX = spawn['x'];
      int startY = spawn['y'];
      int goalX = goal['x'];
      int goalY = goal['y'];

      expect(
        grid[startX][startY],
        isFalse,
        reason: 'Spawn point is inside a wall',
      );
      expect(
        grid[goalX][goalY],
        isFalse,
        reason: 'Goal point is inside a wall',
      );

      // 4. BFS to find a valid path
      bool pathFound = _findPathBFS(
        grid,
        cols,
        rows,
        startX,
        startY,
        goalX,
        goalY,
      );

      expect(
        pathFound,
        isTrue,
        reason: 'No valid path exists from spawn point to goal point!',
      );
    });
  });
}

bool _findPathBFS(
  List<List<bool>> grid,
  int cols,
  int rows,
  int startX,
  int startY,
  int goalX,
  int goalY,
) {
  final queue = <List<int>>[
    [startX, startY],
  ];
  final visited = <String>{'$startX,$startY'};

  // Directions: Up, Down, Left, Right
  final directions = [
    [0, -1],
    [0, 1],
    [-1, 0],
    [1, 0],
  ];

  while (queue.isNotEmpty) {
    final current = queue.removeAt(0);
    final cx = current[0];
    final cy = current[1];

    if (cx == goalX && cy == goalY) {
      return true; // Path found
    }

    for (var dir in directions) {
      final nx = cx + dir[0];
      final ny = cy + dir[1];

      if (nx >= 0 && nx < cols && ny >= 0 && ny < rows) {
        if (!grid[nx][ny] && !visited.contains('$nx,$ny')) {
          visited.add('$nx,$ny');
          queue.add([nx, ny]);
        }
      }
    }
  }

  return false; // No path found
}
