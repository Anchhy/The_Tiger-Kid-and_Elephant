import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';

import '../khmer_puzzle/integration/puzzle_completion_event.dart';
import '../khmer_puzzle/integration/puzzle_request.dart';
import 'input/kid_input_game.dart';

/// Returns the terminal result once the puzzle closes, or null if abandoned.
typedef PuzzleLauncher = Future<PuzzleCompletionEvent?> Function(
  PuzzleRequest request,
);

typedef LevelGameFactory = FlameGame Function(
  String levelId,
  PuzzleLauncher requestPuzzle,
);

FlameGame createLevelGame(String levelId, PuzzleLauncher _) {
  return LevelPreviewGame(levelId: levelId);
}

/// Uses the existing movement prototype while the maze layout is pending.
class LevelPreviewGame extends KidMovementGame {
  LevelPreviewGame({required this.levelId});

  final String levelId;

  @override
  Color backgroundColor() => const Color(0xFF173A28);

  @override
  void pauseEngine() {
    movement.clear();
    super.pauseEngine();
  }
}
