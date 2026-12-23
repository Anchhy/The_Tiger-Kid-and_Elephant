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
import 'ai/tiger_difficulty.dart';
import 'ai/tiger_navigator.dart';
import 'collision/wall_map.dart';
import 'components/elephant_goal_component.dart';
import 'components/kid_component.dart';
import 'components/maze_scenery.dart';
import 'components/tiger_component.dart';
import 'config/level_config.dart';
import 'config/maze_level_loader.dart';
import 'input/kid_input_game.dart';
import 'level_outcome_events.dart';
import 'level_theme.dart';
import 'movement/movement_state.dart';
import 'session/gameplay_session.dart';

export 'config/level_config.dart' show firstLevelId;
export 'config/maze_level_loader.dart' show MazeLevelLoader;

typedef PuzzleLauncher =
    Future<PuzzleCompletionEvent?> Function(PuzzleRequest request);
typedef LevelGameFactory =
    FlameGame Function(String levelId, PuzzleLauncher requestPuzzle);

/// Whether [levelId] has a maze file. Load it with
/// `MazeLevelLoader.instance.load` before creating its game.
bool hasPlayableLevel(String levelId) =>
    MazeLevelLoader.instance.hasLevel(levelId);

FlameGame createLevelGame(String levelId, PuzzleLauncher requestPuzzle) {
  return VillageTrailGame(levelId: levelId, requestPuzzle: requestPuzzle);
}

/// Builds any loaded maze level (walls, Khmer gates, Kid, Tigers and the
/// Elephant) on top of the shared gameplay session.
class VillageTrailGame extends KidMovementGame
    with LevelOutcomeEvents, GameplaySession {
  /// Plays [level], or the level [levelId] already loaded by
  /// [MazeLevelLoader.instance] when [level] is null.
  factory VillageTrailGame({
    required String levelId,
    required PuzzleLauncher requestPuzzle,
    LevelConfig? level,
    LevelTheme? previewTheme,
  }) => VillageTrailGame._(
    levelId,
    level ?? MazeLevelLoader.instance.levelFor(levelId),
    requestPuzzle,
    previewTheme ?? LevelTheme.forLevel(levelId),
  );

  VillageTrailGame._(this.levelId, this._level, this._requestPuzzle, this.theme)
    : super(
        movement: MovementState(cornerAssist: _tileSize * _cornerAssist),
        camera: CameraComponent.withFixedResolution(
          width: _level.cols * _tileSize,
          height: _level.rows * _tileSize,
        ),
      ) {
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  final LevelConfig _level;
  static const _tileSize = 128.0;

  /// Up to 30% of a tile: enough to line the Kid up with a side corridor it
  /// is pushing towards, not enough to pull it round a solid wall.
  static const _cornerAssist = 0.3;
  static const _lessons = {'G1': 'family', 'G2': 'food', 'G3': 'animals'};

  final String levelId;
  final LevelTheme theme;
  MazeScenery? _scenery;
  final PuzzleLauncher _requestPuzzle;
  final _clearedGates = ValueNotifier<int>(0);
  final _puzzleScore = ValueNotifier<int>(0);
  late final Sprite _checkpointArt;
  final _solidWalls = <WallRect>[];
  final _tigerOnlyWalls = <WallRect>[];
  late final _safeCells = _level.safeCells;
  final _lockedPaths = <GridCoord, RectangleComponent>{};
  final _markers = <KhmerPuzzleGateConfig, SpriteComponent>{};
  final _rewardedPuzzles = <String>{};
  final _requests = <String, PuzzleRequest>{};
  final _solved = <KhmerPuzzleGateConfig>{};
  KhmerPuzzleGateConfig? _occupiedGate;
  bool _openingPuzzle = false;

  /// The level being played.
  LevelConfig get level => _level;

  ValueListenable<int> get clearedGates => _clearedGates;
  ValueListenable<int> get puzzleScore => _puzzleScore;
  int get gateCount => _level.puzzleGates.length;
  double get boardAspectRatio => _level.cols / _level.rows;

  @override
  World get gameplayScene => world;

  @override
  Color backgroundColor() => theme.background;

  static Vector2 _center(GridCoord cell) =>
      Vector2((cell.col + 0.5) * _tileSize, (cell.row + 0.5) * _tileSize);

  static GridCoord _cellAt(Vector2 position) => GridCoord(
    (position.y / _tileSize).floor(),
    (position.x / _tileSize).floor(),
  );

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
      final request = _puzzleRequestFor(gate);
      request.validate();
      _requests[gate.gateId] = request;
    }
    final grid = _level.buildTypedGrid();
    if (theme != LevelTheme.classic) {
      world.add(_scenery = MazeScenery(grid, theme, _tileSize));
    }
    for (var row = 0; row < _level.rows; row++) {
      // One rectangle per run of wall tiles keeps collision checks short.
      var runStart = -1;
      for (var col = 0; col <= _level.cols; col++) {
        final isWall = col < _level.cols && grid[row][col] == MazeTileType.wall;
        if (isWall && runStart < 0) runStart = col;
        if (!isWall && runStart >= 0) {
          _solidWalls.add(
            WallRect(
              runStart * _tileSize,
              row * _tileSize,
              (col - runStart) * _tileSize,
              _tileSize,
            ),
          );
          runStart = -1;
        }
      }
      if (theme != LevelTheme.classic) continue;
      for (var col = 0; col < _level.cols; col++) {
        final cell = GridCoord(row, col);
        final isWall = grid[row][col] == MazeTileType.wall;
        world.add(
          RectangleComponent(
            position: _center(cell),
            anchor: Anchor.center,
            size: Vector2.all(_tileSize - 2),
            priority: -3,
            paint: Paint()..color = isWall ? theme.wall : theme.floor,
          ),
        );
      }
    }

    // Safe zones and alcoves are open to the Kid but solid to the Tigers.
    _tigerOnlyWalls.addAll(_safeCells.map(_bounds));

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
            // Level tuning plus the fairness cap (the Kid can always walk
            // away from a chase).
            config: TigerDifficulty.fromObstacle(
              tiger,
              tileSize: _tileSize,
              kidWalkSpeed: movement.walkSpeed,
            ).toConfig(),
            // Each Tiger gets its own navigator: it caches that Tiger's route.
            navigator: GridNavigator(
              tileSize: _tileSize,
              rows: _level.rows,
              cols: _level.cols,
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
          paint: Paint()..color = theme.locked,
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
    final kidWalls = [..._solidWalls, ..._lockedPaths.keys.map(_bounds)];
    walls = WallMap(kidWalls);
    tigerWalls = WallMap([...kidWalls, ..._tigerOnlyWalls]);
  }

  @override
  bool isSafePosition(Vector2 position) =>
      _safeCells.contains(_cellAt(position));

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

  /// The puzzle a gate asks for.
  ///
  /// * Village Trail keeps its own matching rounds.
  /// * Other levels use the question the puzzle module assigned to the gate.
  /// * A gate with no assigned question (a level whose curated questions are
  ///   not written yet) gets a puzzle built from the puzzle module's profile
  ///   for the level, so the level still loads and plays. An assigned
  ///   question always takes precedence.
  PuzzleRequest _puzzleRequestFor(KhmerPuzzleGateConfig gate) {
    if (levelId == firstLevelId) {
      return PuzzleRequest(
        levelId: levelId,
        puzzleType: PuzzleType.wordMatching,
        difficulty: PuzzleDifficulty.easy,
        category: _lessons[gate.gateId],
      );
    }
    const service = PuzzleDifficultyService();
    return service.buildRequestForCheckpoint(
          levelId: levelId,
          gateId: gate.gateId,
        ) ??
        service.buildRequestForLevel(levelId: levelId);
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
    _scenery?.release();
    _clearedGates.dispose();
    _puzzleScore.dispose();
    super.onDispose();
  }
}
