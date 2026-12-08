import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';

import '../khmer_puzzle/integration/puzzle_completion_event.dart';
import '../khmer_puzzle/integration/puzzle_request.dart';
import '../khmer_puzzle/models/puzzle_enums.dart';
import 'components/kid_component.dart';
import 'input/kid_input_game.dart';
import 'level_outcome_events.dart';
import 'collision/wall_map.dart';
import 'config/level_config.dart';

/// Returns the terminal result once the puzzle closes, or null if abandoned.
typedef PuzzleLauncher = Future<PuzzleCompletionEvent?> Function(
  PuzzleRequest request,
);

typedef LevelGameFactory = FlameGame Function(
  String levelId,
  PuzzleLauncher requestPuzzle,
);

FlameGame createLevelGame(String levelId, PuzzleLauncher requestPuzzle) {
  return LevelPreviewGame(levelId: levelId, requestPuzzle: requestPuzzle);
}

/// Uses the existing movement prototype while the maze layout is pending.
class LevelPreviewGame extends KidMovementGame with LevelOutcomeEvents {
  LevelPreviewGame({required this.levelId, required PuzzleLauncher requestPuzzle})
      : _requestPuzzle = requestPuzzle;

  final String levelId;
  final PuzzleLauncher _requestPuzzle;
  final _checkpoint = SpriteComponent(
    anchor: Anchor.center,
    size: Vector2(48, 62),
    priority: -1,
  );
  bool _wasInsideCheckpoint = false;
  bool _checkpointOpening = false;
  bool _checkpointSolved = false;

  PuzzleRequest get _previewPuzzle => PuzzleRequest(
    levelId: levelId,
    puzzleType: PuzzleType.wordMatching,
    difficulty: PuzzleDifficulty.easy,
    category: 'animals',
  );

  @override
  Color backgroundColor() => const Color(0xFF173A28);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    
    // Level config map logic removed as we transition to Dart class based config
    
    // Create collision geometry and visual placeholders for walls based on level1VillageTrailConfig
    final wallRects = <WallRect>[];
    const double gridSize = 128.0;
    
    final typedGrid = level1VillageTrailConfig.buildTypedGrid();
    for(int r = 0; r < typedGrid.length; r++) {
       for(int c = 0; c < typedGrid[r].length; c++) {
           if (typedGrid[r][c] == MazeTileType.wall) {
               final left = c * gridSize;
               final top = r * gridSize;
               wallRects.add(WallRect(left, top, gridSize, gridSize));
               
               await add(
                  RectangleComponent(
                    position: Vector2(left, top),
                    size: Vector2(gridSize, gridSize),
                    paint: Paint()..color = const Color(0xFF0F2B1D),
                  ),
                );
           }
       }
    }
    walls = WallMap(wallRects);
    
    // Position player spawn
    attachKid(Kid(
      movement: movement,
      initialPosition: Vector2(
        level1VillageTrailConfig.kidSpawn.col * gridSize + gridSize / 2,
        level1VillageTrailConfig.kidSpawn.row * gridSize + gridSize / 2,
      ),
    ));
    
    // Load and position checkpoint marker
    _checkpoint.sprite = await Sprite.load('levels/level_stele_checkpoint.png');
    if (level1VillageTrailConfig.puzzleGates.isNotEmpty) {
      final cp = level1VillageTrailConfig.puzzleGates[0].location;
      _checkpoint.position.setValues(
        cp.col * gridSize + gridSize / 2,
        cp.row * gridSize + gridSize / 2,
      );
    }
    await add(_checkpoint);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final player = kid;
    if (_checkpointSolved ||
        !_checkpoint.isMounted ||
        player == null ||
        !player.isMounted) {
      return;
    }

    final inside = _checkpoint.containsPoint(player.position);
    final entered = inside && !_wasInsideCheckpoint;
    _wasInsideCheckpoint = inside;
    if (entered) unawaited(openCheckpoint());
  }

  /// Also used by the debug shortcut for reaching the preview checkpoint.
  Future<void> openCheckpoint() async {
    if (!isAttached ||
        _checkpointOpening ||
        _checkpointSolved ||
        outcome != null) {
      return;
    }
    _checkpointOpening = true;
    try {
      final result = await _requestPuzzle(_previewPuzzle);
      if (isAttached &&
          result != null &&
          result.isCompleted &&
          result.isCorrect) {
        _checkpointSolved = true;
        _checkpoint.removeFromParent();
      }
    } finally {
      _checkpointOpening = false;
    }
  }

  @override
  void pauseEngine() {
    movement.clear();
    super.pauseEngine();
  }
}
