import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../khmer_puzzle/integration/puzzle_completion_event.dart';
import '../khmer_puzzle/integration/puzzle_request.dart';
import '../khmer_puzzle/models/puzzle_enums.dart';
import '../khmer_puzzle/services/puzzle_difficulty_service.dart';
import 'ai/tiger_brain.dart';
import 'collision/wall_map.dart';
import 'components/elephant_goal_component.dart';
import 'components/kid_component.dart';
import 'components/tiger_component.dart';
import 'config/level_config.dart';
import 'input/kid_input_game.dart';
import 'level_outcome_events.dart';
import 'session/gameplay_session.dart';

export 'config/level_config.dart' show firstLevelId;

typedef PuzzleLauncher =
    Future<PuzzleCompletionEvent?> Function(PuzzleRequest request);
typedef LevelGameFactory =
    FlameGame Function(String levelId, PuzzleLauncher requestPuzzle);

const _levels = {
  firstLevelId: level1VillageTrailConfig,
  secondLevelId: level2RiverCrossingConfig,
};

bool hasPlayableLevel(String levelId) => _levels.containsKey(levelId);

FlameGame createLevelGame(String levelId, PuzzleLauncher requestPuzzle) {
  return VillageTrailGame(levelId: levelId, requestPuzzle: requestPuzzle);
}

/// Connects the configured maze and Khmer gates to the existing gameplay session.
class VillageTrailGame extends KidMovementGame
    with LevelOutcomeEvents, GameplaySession {
  factory VillageTrailGame({
    required String levelId,
    required PuzzleLauncher requestPuzzle,
  }) {
    final level = _levels[levelId];
    if (level == null) {
      throw ArgumentError.value(levelId, 'levelId', 'Level is unavailable');
    }
    return VillageTrailGame._(levelId, level, requestPuzzle);
  }

  VillageTrailGame._(this.levelId, this._level, this._requestPuzzle)
    : super(
        camera: CameraComponent.withFixedResolution(
          width: _level.cols * _tileSize,
          height: _level.rows * _tileSize,
        ),
      ) {
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  final LevelConfig _level;
  static const _tileSize = 128.0;
  static const _lessons = {'G1': 'family', 'G2': 'food', 'G3': 'animals'};

  final String levelId;
  final PuzzleLauncher _requestPuzzle;
  final _clearedGates = ValueNotifier<int>(0);
  final _puzzleScore = ValueNotifier<int>(0);
  late final Sprite _checkpointArt;
  final _solidWalls = <WallRect>[];
  final _lockedPaths = <GridCoord, RectangleComponent>{};
  final _markers = <KhmerPuzzleGateConfig, SpriteComponent>{};
  final _rewardedPuzzles = <String>{};
  final _requests = <String, PuzzleRequest>{};
  final _solved = <KhmerPuzzleGateConfig>{};
  KhmerPuzzleGateConfig? _occupiedGate;
  bool _openingPuzzle = false;

  ValueListenable<int> get clearedGates => _clearedGates;
  ValueListenable<int> get puzzleScore => _puzzleScore;
  int get gateCount => _level.puzzleGates.length;
  double get boardAspectRatio => _level.cols / _level.rows;

  @override
  World get gameplayScene => world;

  @override
  Color backgroundColor() => const Color(0xFF14271F);

  static Vector2 _center(GridCoord cell) =>
      Vector2((cell.col + 0.5) * _tileSize, (cell.row + 0.5) * _tileSize);

  static WallRect _bounds(GridCoord cell) => WallRect(
    cell.col * _tileSize,
    cell.row * _tileSize,
    _tileSize,
    _tileSize,
  );

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    _level.validateMaze();
    for (final gate in _level.puzzleGates) {
      // Preserve Village Trail's matching rounds. River Crossing uses the
      // verified vocabulary and tile modes assigned by the puzzle module.
      final request = levelId == firstLevelId
          ? PuzzleRequest(
              levelId: levelId,
              puzzleType: PuzzleType.wordMatching,
              difficulty: PuzzleDifficulty.easy,
              category: _lessons[gate.gateId],
            )
          : const PuzzleDifficultyService().buildRequestForCheckpoint(
              levelId: levelId,
              gateId: gate.gateId,
            );
      if (request == null) {
        throw FormatException('Missing puzzle for ${gate.gateId}');
      }
      request.validate();
      _requests[gate.gateId] = request;
    }
    final grid = _level.buildTypedGrid();
    for (var row = 0; row < _level.rows; row++) {
      for (var col = 0; col < _level.cols; col++) {
        final cell = GridCoord(row, col);
        final isWall = grid[row][col] == MazeTileType.wall;
        if (isWall) _solidWalls.add(_bounds(cell));
        world.add(
          RectangleComponent(
            position: _center(cell),
            anchor: Anchor.center,
            size: Vector2.all(_tileSize - 2),
            priority: -3,
            paint: Paint()
              ..color = isWall
                  ? const Color(0xFF34493A)
                  : const Color(0xFFDBBC78),
          ),
        );
      }
    }

    _checkpointArt = await Sprite.load('levels/level_stele_checkpoint.png');
    for (final gate in _level.puzzleGates) {
      _lockGate(gate);
    }
    _updateWalls();

    attachKid(
      Kid(movement: movement, initialPosition: _center(_level.kidSpawn)),
    );
    setElephantGoal(ElephantGoal(position: _center(_level.elephantGoal)));
    // Keep the one-shot goal detector idle until every gate is solved.
    elephantGoal!.visitor = null;
    for (final tiger in _level.tigers) {
      addTiger(
        Tiger(
          position: _center(tiger.spawnLocation),
          brain: TigerBrain(
            config: TigerConfig(
              prowlSpeed: _tileSize / tiger.secondsPerTile,
              detectionRange: _tileSize * tiger.proximityAlertRadius,
              loseRange: _tileSize * (tiger.proximityAlertRadius + 1),
            ),
            patrolRoute: [
              for (final cell in tiger.patrolWaypoints)
                (
                  x: (cell.col + 0.5) * _tileSize,
                  y: (cell.row + 0.5) * _tileSize,
                ),
            ],
          ),
        ),
      );
    }
  }

  void _lockGate(KhmerPuzzleGateConfig gate) {
    final marker = SpriteComponent(
      sprite: _checkpointArt,
      position: _center(gate.location),
      anchor: Anchor.center,
      size: Vector2(72, 93),
      priority: -1,
    );
    _markers[gate] = marker;
    world.add(marker);
    for (final path in gate.tilesToReveal) {
      _lockedPaths.putIfAbsent(path, () {
        final cover = RectangleComponent(
          position: _center(path),
          anchor: Anchor.center,
          size: Vector2.all(_tileSize - 2),
          priority: 1,
          paint: Paint()..color = const Color(0xFF5D6F4F),
        );
        world.add(cover);
        return cover;
      });
    }
  }

  @override
  void retry() {
    super.retry();
    elephantGoal?.visitor = null;
    _occupiedGate = null;
    _openingPuzzle = false;
    for (final gate in _solved) {
      _lockGate(gate);
    }
    _updateWalls();
    _solved.clear();
    _rewardedPuzzles.clear();
    _puzzleScore.value = 0;
    _clearedGates.value = 0;
  }

  void _updateWalls() {
    walls = WallMap([..._solidWalls, ..._lockedPaths.keys.map(_bounds)]);
  }

  @override
  void reportOutcome(LevelOutcome outcome) {
    if (paused || _openingPuzzle) return;
    if (outcome == LevelOutcome.elephantReached &&
        (_solved.length != gateCount || elephantGoal?.reached != true)) {
      return;
    }
    super.reportOutcome(outcome);
  }

  @override
  void update(double dt) {
    if (paused || _openingPuzzle) return;
    super.update(dt);
    final player = kid;
    if (!isPlaying || player == null || !player.isMounted) {
      return;
    }
    for (final MapEntry(key: gate, value: marker) in _markers.entries) {
      if (_solved.contains(gate) || !marker.containsPoint(player.position)) {
        continue;
      }
      if (_occupiedGate != gate) {
        _occupiedGate = gate;
        unawaited(_openGate(gate));
      }
      return;
    }
    _occupiedGate = null;
  }

  Future<void> _openGate(KhmerPuzzleGateConfig gate) async {
    final startedOn = attempt;
    _openingPuzzle = true;
    try {
      final request = _requests[gate.gateId]!;
      final result = await _requestPuzzle(request);
      final target = request.configuration.targetVocabularyId;
      if (attempt != startedOn ||
          !isAttached ||
          !isPlaying ||
          result == null ||
          !result.isPassed ||
          result.levelId != levelId ||
          result.puzzleType != request.puzzleType ||
          result.difficulty != request.difficulty ||
          (target != null && result.vocabularyId != target) ||
          result.attempts < 1 ||
          result.hintsUsed < 0 ||
          result.puzzleId.trim().isEmpty ||
          (result.score ?? 0) < 0 ||
          !_rewardedPuzzles.add(result.puzzleId)) {
        return;
      }
      _solved.add(gate);
      _markers[gate]?.removeFromParent();
      for (final cell in gate.tilesToReveal) {
        _lockedPaths.remove(cell)?.removeFromParent();
      }
      _updateWalls();
      if (_solved.length == gateCount) {
        elephantGoal!.visitor = kid;
      }
      if (result.score case final score?) {
        _puzzleScore.value += score;
      }
      _clearedGates.value = _solved.length;
    } finally {
      if (attempt == startedOn) _openingPuzzle = false;
    }
  }

  @override
  void onDispose() {
    _clearedGates.dispose();
    _puzzleScore.dispose();
    super.onDispose();
  }
}
