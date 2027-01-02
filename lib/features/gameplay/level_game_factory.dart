import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../khmer_puzzle/integration/puzzle_completion_event.dart';
import '../khmer_puzzle/integration/puzzle_request.dart';
import '../level_updates/models/level_package.dart';
import 'ai/tiger_brain.dart';
import 'ai/tiger_difficulty.dart';
import 'ai/tiger_navigator.dart';
import 'collision/wall_map.dart';
import 'components/elephant_goal_component.dart';
import 'components/kid_component.dart';
import 'components/maze_art.dart';
import 'components/maze_scenery.dart';
import 'components/tiger_component.dart';
import 'config/level_config.dart';
import 'config/maze_level_loader.dart';
import 'config/playable_maze.dart';
import 'input/kid_input_game.dart';
import 'level_outcome_events.dart';
import 'level_theme.dart';
import 'maze_brush.dart';
import 'maze_skin.dart';
import 'movement/movement_state.dart';
import 'session/gameplay_session.dart';

export 'config/level_config.dart' show firstLevelId;
export 'config/maze_level_loader.dart' show MazeLevelLoader;

typedef PuzzleLauncher =
    Future<PuzzleCompletionEvent?> Function(PuzzleRequest request);
typedef LevelGameFactory =
    FlameGame Function(String levelId, PuzzleLauncher requestPuzzle);

/// Whether [levelId] has a shipped maze file registered in the loader.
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
  }) => VillageTrailGame.fromMaze(
    PlayableMaze(
      levelId,
      level ?? MazeLevelLoader.instance.levelFor(levelId),
      allowProfileFallback: true,
    ),
    requestPuzzle,
    previewTheme: previewTheme,
  );

  VillageTrailGame.fromMaze(
    PlayableMaze maze,
    this._requestPuzzle, {
    LevelTheme? previewTheme,
  }) : levelId = maze.id,
       _level = maze.level,
       _package = maze.package,
       _requests = maze.requests,
       _extraLivesLeft = (maze.package?.metadata.initialLives ?? 1) - 1,
       skin = previewTheme == null
           ? (maze.package != null
                 ? (maze.package!.metadata.visual.resolvedSkin ??
                       MazeSkin.forLevel(maze.level.levelNumber))
                 : MazeSkin.forLevel(maze.level.levelNumber))
           : null,
       theme =
           previewTheme ??
           (maze.package?.metadata.visual.resolvedTheme ??
               LevelTheme.forLevel(maze.id)),
       super(
         movement: MovementState(cornerAssist: _tileSize * _cornerAssist),
         camera: CameraComponent.withFixedResolution(
           width: maze.level.cols * _tileSize,
           height: maze.level.rows * _tileSize,
         ),
       ) {
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  final LevelConfig _level;
  final LevelPackage? _package;
  int _extraLivesLeft;
  static const _tileSize = 128.0;

  /// Up to 30% of a tile: enough to line the Kid up with a side corridor it
  /// is pushing towards, not enough to pull it round a solid wall.
  static const _cornerAssist = 0.3;

  final String levelId;
  final LevelTheme theme;
  final MazeSkin? skin;
  MazeScenery? _scenery;
  MazeEffects? _effects;
  final _dragAccum = Vector2.zero();
  double _dragHeldSeconds = 0;
  double _swipeRemainingSeconds = 0;
  final PuzzleLauncher _requestPuzzle;
  final _clearedGates = ValueNotifier<int>(0);
  final _puzzleScore = ValueNotifier<int>(0);
  late final Sprite _checkpointArt;
  final _brushArt = <MazeBrushTool, Sprite>{};
  final _solidWalls = <WallRect>[];
  final _tigerOnlyWalls = <WallRect>[];
  late final _safeCells = _level.safeCells;
  final _lockedPaths = <GridCoord, RectangleComponent>{};
  final _markers = <KhmerPuzzleGateConfig, PositionComponent>{};
  final _rewardedPuzzles = <String>{};
  final Map<String, PuzzleRequest> _requests;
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
  int get remainingLives =>
      sessionState == GameSessionState.lost ? 0 : 1 + _extraLivesLeft;

  @override
  World get gameplayScene => world;

  @override
  Color backgroundColor() => skin?.dark ?? theme.background;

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

    final grid = _level.buildTypedGrid();
    MazeArt? art;
    if (skin case final appearance?) {
      await MazeArt.load(appearance);
      art = MazeArt(appearance, _level);
      world.add(_scenery = MazeScenery(grid, theme, _tileSize, art: art));
    } else if (theme != LevelTheme.classic) {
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
      if (_scenery != null) continue;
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

    final images = _package?.metadata.visual.brushImages;
    if (images != null && images.isNotEmpty) {
      for (final entry in images.entries) {
        _brushArt[entry.key] = Sprite(await entry.value.decode());
      }
      _addBrushTiles(grid);
    }
    final customKid = _brushArt[MazeBrushTool.kidSpawn];
    final customTiger = _brushArt[MazeBrushTool.tigerSpawn];

    // Safe zones and alcoves are open to the Kid but solid to the Tigers.
    _tigerOnlyWalls.addAll(_safeCells.map(_bounds));

    if (skin == null) {
      _checkpointArt = await Sprite.load('levels/level_stele_checkpoint.png');
    }
    for (final gate in _level.puzzleGates) {
      _lockGate(gate);
    }
    _updateWalls();

    attachKid(
      Kid(
        movement: movement,
        initialPosition: _center(_level.kidSpawn),
        poses: customKid == null
            ? art?.kidPoses()
            : (
                idle: customKid,
                walk: [customKid],
                run: [customKid],
                happy: customKid,
              ),
      ),
    );
    setElephantGoal(
      ElephantGoal(
        position: _center(_level.elephantGoal),
        sprite:
            _brushArt[MazeBrushTool.elephantGoal] ??
            art?.sprite('elephant_idle'),
        targetHeight: art == null ? 110 : 122,
      ),
    );
    // Keep the one-shot goal detector idle until every gate is solved.
    elephantGoal!.visitor = null;
    for (final tiger in _level.tigers) {
      addTiger(
        Tiger(
          position: _center(tiger.spawnLocation),
          targetHeight: customTiger != null
              ? 116
              : art == null
              ? 72
              : 126,
          walkFrames: customTiger != null
              ? [customTiger]
              : art == null
              ? null
              : [art.sprite('tiger_idle'), art.sprite('tiger_step')],
          facesLeft: art != null,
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
    if (art != null) {
      final effects = _effects = MazeEffects(
        art: art,
        kid: kid!,
        tigers: tigers,
        allGatesSolved: () => _solved.length == gateCount,
      );
      world.add(effects);
      world.add(
        MazeForegroundEffects(
          art: art,
          effects: effects,
          tigers: tigers,
          allGatesSolved: () => _solved.length == gateCount,
        ),
      );
    }
  }

  // Artwork is a separate layer. The original grid still controls collision,
  // patrols, gate triggers, and the safe cells.
  void _addBrushTiles(List<List<MazeTileType>> grid) {
    void place(MazeBrushTool tool, GridCoord cell, double size) {
      final sprite = _brushArt[tool];
      if (sprite == null) return;
      world.add(
        SpriteComponent(
          sprite: sprite,
          position: _center(cell),
          size: Vector2.all(size),
          anchor: Anchor.center,
          priority: -2,
        ),
      );
    }

    for (final (row, tiles) in grid.indexed) {
      for (final (col, tile) in tiles.indexed) {
        final cell = GridCoord(row, col);
        place(
          tile == MazeTileType.wall
              ? MazeBrushTool.wall
              : MazeBrushTool.openPath,
          cell,
          _tileSize,
        );
        if (tile == MazeTileType.minorBranchBonus) {
          place(MazeBrushTool.bonusScroll, cell, 88);
        }
      }
    }
    for (final cell in _level.safeWaitingAlcoves) {
      place(MazeBrushTool.safeAlcove, cell, 88);
    }
    for (final cell in _level.tigers.expand((t) => t.patrolWaypoints).toSet()) {
      place(MazeBrushTool.tigerWaypoint, cell, 52);
    }
  }

  void _lockGate(KhmerPuzzleGateConfig gate) {
    final customGate = _brushArt[MazeBrushTool.puzzleGate];
    final marker = skin != null && customGate == null
        ? ScrollMarker(_center(gate.location))
        : SpriteComponent(
            sprite: customGate ?? _checkpointArt,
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
          priority: skin == null ? 1 : -2,
          paint: Paint()
            ..color = skin?.dark.withValues(alpha: .58) ?? theme.locked,
        );
        final lock = _brushArt[MazeBrushTool.gateLockedTile];
        if (lock != null) {
          cover.add(SpriteComponent(sprite: lock, size: cover.size.clone()));
        }
        world.add(cover);
        return cover;
      });
    }
  }

  @override
  void retry() {
    super.retry();
    _extraLivesLeft = (_package?.metadata.initialLives ?? 1) - 1;
    _swipeRemainingSeconds = 0;
    _effects?.reset();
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
    if (outcome == LevelOutcome.tigerCaughtKid && _extraLivesLeft > 0) {
      _extraLivesLeft--;
      stopMovement();
      kid?.respawn();
      for (final tiger in tigers) {
        tiger.respawn();
      }
      return;
    }
    super.reportOutcome(outcome);
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _swipeRemainingSeconds = 0;
    if (skin == null) return;
    _dragAccum.setZero();
    _dragHeldSeconds = 0;
    movement.clearDrag();
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (paused) return;
    if (skin == null) {
      super.onDragUpdate(event);
      return;
    }
    _dragAccum.add(event.canvasDelta);
    movement.setDragDelta(_dragAccum.x, _dragAccum.y);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    if (skin != null &&
        movement.hasDrag &&
        _dragHeldSeconds < 0.26 &&
        _dragAccum.length > 24) {
      super.onDragEnd(event);
      // Re-apply swipe vector for the remainder of one tile step.
      final remaining = (_tileSize / movement.walkSpeed) - _dragHeldSeconds;
      if (remaining > 0) {
        movement.setDragDelta(_dragAccum.x, _dragAccum.y);
        _swipeRemainingSeconds = remaining;
        return;
      }
    }
    _swipeRemainingSeconds = 0;
    super.onDragEnd(event);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    _swipeRemainingSeconds = 0;
    super.onDragCancel(event);
  }

  @override
  void pauseEngine() {
    _swipeRemainingSeconds = 0;
    super.pauseEngine();
  }

  /// A screen-reader activation moves one tile through the usual collision checks.
  void stepDirection(MovementDirection direction) {
    if (paused || _openingPuzzle || isDragged) return;
    final (dx, dy) = switch (direction) {
      MovementDirection.up => (0.0, -_tileSize),
      MovementDirection.down => (0.0, _tileSize),
      MovementDirection.left => (-_tileSize, 0.0),
      MovementDirection.right => (_tileSize, 0.0),
    };
    movement.setDragDelta(dx, dy);
    _swipeRemainingSeconds = _tileSize / movement.walkSpeed;
  }

  /// Clears any active movement or swipe input (used by the Wait control).
  void stopMovement() {
    _swipeRemainingSeconds = 0;
    movement.clear();
  }

  @override
  void update(double dt) {
    if (paused || _openingPuzzle) return;
    if (skin != null || _swipeRemainingSeconds > 0) {
      if (isDragged && movement.hasDrag) {
        _dragHeldSeconds += dt;
      } else if (_swipeRemainingSeconds > 0) {
        if (movement.pressedDirections.isNotEmpty || !movement.hasDrag) {
          _swipeRemainingSeconds = 0;
        } else if (dt >= _swipeRemainingSeconds) {
          final slice = _swipeRemainingSeconds;
          _swipeRemainingSeconds = 0;
          super.update(slice);
          movement.clearDrag();
          final rest = dt - slice;
          if (rest > 0) super.update(rest);
          _checkGates();
          return;
        } else {
          _swipeRemainingSeconds -= dt;
        }
      }
    }
    super.update(dt);
    _checkGates();
  }

  void _checkGates() {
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
      _effects?.collect(gate.location);
      kid?.celebrate();
      for (final cell in gate.tilesToReveal) {
        _lockedPaths.remove(cell)?.removeFromParent();
      }
      _updateWalls();
      if (_solved.length == gateCount) {
        elephantGoal!.visitor = kid;
      }
      final customScoring = _package?.metadata.scoreSettings;
      if (customScoring != null) {
        final base = customScoring.basePointsPerGate;
        final penalty = (result.attempts - 1) * customScoring.retryPenalty;
        final bonus = result.attempts == 1 && result.hintsUsed == 0
            ? customScoring.perfectBonus
            : 0;
        _puzzleScore.value += math.max(0, base - penalty) + bonus;
      } else if (result.score case final score?) {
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
    for (final sprite in _brushArt.values) {
      sprite.image.dispose();
    }
    _brushArt.clear();
    _clearedGates.dispose();
    _puzzleScore.dispose();
    super.onDispose();
  }
}
