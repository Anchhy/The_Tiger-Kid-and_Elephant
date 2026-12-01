import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';

import '../khmer_puzzle/integration/puzzle_completion_event.dart';
import '../khmer_puzzle/integration/puzzle_request.dart';
import '../khmer_puzzle/models/puzzle_enums.dart';
import 'input/kid_input_game.dart';
import 'level_outcome_events.dart';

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
  LevelPreviewGame({required this.levelId, required this._requestPuzzle});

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
    puzzleType: PuzzleType.pictureMatching,
    difficulty: PuzzleDifficulty.easy,
    category: 'animals',
    configuration: const PuzzleRequestConfig(targetVocabularyId: 'tiger'),
  );

  @override
  Color backgroundColor() => const Color(0xFF173A28);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _checkpoint.sprite = await Sprite.load('levels/level_stele_checkpoint.png');
    await add(_checkpoint);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _checkpoint.position.setValues(size.x * 0.75, size.y * 0.5);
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
