# Level 1 Maze Design Document

## Overview
- **Level ID:** `level_1`
- **Name:** "The Jungle Outskirts"
- **Grid Size:** 20 columns by 15 rows (Tile Size: 64px)

## Player Navigation
- **Spawn Point:** `(2, 7)`
- **Goal Point:** `(18, 7)`

## Obstacles and Walls
The level contains bounding walls around the outer perimeter to keep the player contained, along with a few interior blockers to create a mild maze path.
- Top and bottom boundaries.
- Left and right boundaries.
- Central blockades mapping out a C-shaped interior path that the player must navigate.

## Gameplay Elements (Puzzles)
- **Checkpoint 1:** Located at `(10, 2)`.
  - **Type:** Word Matching
  - **Category:** Animals
  - *Note:* The player must complete this puzzle successfully to unlock the final stretch towards the goal.

## Path Validation
Automated BFS validation is configured in `test/features/gameplay/maze_validation_test.dart` to verify that there is at least one unbroken, walkable path from the `spawnPoint` to the `goal` in the defined coordinate space, ensuring the player is never trapped by layout misconfigurations.
