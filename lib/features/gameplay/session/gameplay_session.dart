import 'package:flame/components.dart';

import '../collision/wall_map.dart';
import '../components/elephant_goal_component.dart';
import '../components/kid_component.dart';
import '../components/tiger_component.dart';
import '../input/kid_input_game.dart';
import '../level_outcome_events.dart';

/// Where the current attempt at a level stands.
enum GameSessionState {
  /// The attempt is in progress.
  playing,

  /// The Kid reached the Elephant ([LevelOutcome.elephantReached]).
  won,

  /// The Tiger caught the Kid ([LevelOutcome.tigerCaughtKid]).
  lost,
}

/// Win, game over and retry for one gameplay session.
///
/// Add it to a level game alongside the existing outcome events:
///
/// ```dart
/// class MazeGame extends KidMovementGame
///     with LevelOutcomeEvents, GameplaySession { ... }
/// ```
///
/// then register the level's characters with [addTiger] and [setElephantGoal].
///
/// * **Win**: the Kid entering the Elephant's goal reports
///   [LevelOutcome.elephantReached].
/// * **Game over**: a Tiger's collision box overlapping the Kid's reports
///   [LevelOutcome.tigerCaughtKid].
///
/// Both go through `reportOutcome`, so each attempt has exactly one outcome
/// and the host's existing `outcomes` listener (e.g. `GameScreen`) is
/// notified once. When an outcome is reported the Kid and the Tigers freeze
/// and held movement input is dropped. If both happen on the same update, the
/// win counts (the goal is checked while components update; catches after).
///
/// **Retry**: [retry] starts a fresh attempt in this same game instance; it
/// adds no components and no listeners. The host is responsible for its own
/// UI. For `GameScreen` (M5) that means, in a Retry button handler:
///
/// ```dart
/// (game as GameplaySession).retry();   // also resumes the engine
/// setState(() => _levelOutcome = null);
/// ```
///
/// Tiger capture ends the maze attempt. Puzzle retries are independent.
mixin GameplaySession on KidMovementGame, LevelOutcomeEvents {
  final List<Tiger> _tigers = [];
  ElephantGoal? _elephantGoal;
  WallMap? _tigerWalls;
  int _attempt = 1;

  /// The Tigers registered with [addTiger].
  List<Tiger> get tigers => List.unmodifiable(_tigers);

  /// The goal registered with [setElephantGoal], if any.
  ElephantGoal? get elephantGoal => _elephantGoal;

  /// 1 for the first attempt, increased by each [retry].
  int get attempt => _attempt;

  GameSessionState get sessionState => switch (outcome) {
    null => GameSessionState.playing,
    LevelOutcome.elephantReached => GameSessionState.won,
    LevelOutcome.tigerCaughtKid => GameSessionState.lost,
  };

  int get remainingLives => sessionState == GameSessionState.lost ? 0 : 1;

  bool get isPlaying => outcome == null;

  /// Walls the Tigers collide with: [walls] unless the level sets its own,
  /// for example to add tiles only the Kid may enter.
  WallMap get tigerWalls => _tigerWalls ?? walls;

  set tigerWalls(WallMap? value) {
    _tigerWalls = value;
    for (final tiger in _tigers) {
      tiger.walls = tigerWalls;
    }
  }

  /// Whether a Kid at [position] is out of the Tigers' reach: they neither
  /// hunt nor catch the Kid there. Nowhere is safe unless a level says so.
  bool isSafePosition(Vector2 position) => false;

  /// Adds [tiger] to the game, hunting the Kid and colliding with
  /// [tigerWalls].
  void addTiger(Tiger tiger) {
    tiger
      ..target = kid
      ..walls = tigerWalls
      ..isSafe = isSafePosition
      ..enabled = isPlaying;
    _tigers.add(tiger);
    gameplayScene.add(tiger);
  }

  /// Adds [goal] to the game as this level's win condition. Its `onReached`
  /// callback is taken over to report [LevelOutcome.elephantReached].
  void setElephantGoal(ElephantGoal goal) {
    _elephantGoal?.removeFromParent();
    goal
      ..visitor = kid
      ..onReached = () => reportOutcome(LevelOutcome.elephantReached);
    _elephantGoal = goal;
    gameplayScene.add(goal);
  }

  @override
  set walls(WallMap value) {
    super.walls = value;
    for (final tiger in _tigers) {
      tiger.walls = tigerWalls;
    }
  }

  @override
  void attachKid(Kid player) {
    super.attachKid(player);
    for (final tiger in _tigers) {
      tiger.target = player;
    }
    _elephantGoal?.visitor = player;
  }

  @override
  void reportOutcome(LevelOutcome outcome) {
    final wasPlaying = isPlaying;
    super.reportOutcome(outcome);
    if (wasPlaying && !isPlaying) {
      _freeze();
    }
  }

  @override
  void update(double dt) {
    // Where everyone starts this frame, so a catch is detected even when a
    // long frame (or a sprint) carries the Kid and a Tiger past each other.
    final kidFrom = kid?.position.clone();
    final tigersFrom = [for (final tiger in _tigers) tiger.position.clone()];
    super.update(dt);
    if (!paused && isPlaying && _caughtByTiger(kidFrom, tigersFrom)) {
      reportOutcome(LevelOutcome.tigerCaughtKid);
    }
  }

  /// Starts a fresh attempt: the Kid and the Tigers go back to their spawn
  /// points, the Tigers forget the Kid, the goal and the outcome are cleared,
  /// held movement input is dropped, and the engine resumes if it was paused.
  void retry() {
    movement.clear();
    kid
      ?..respawn()
      ..enabled = true;
    for (final tiger in _tigers) {
      tiger
        ..respawn()
        ..enabled = true;
    }
    _elephantGoal?.reset();
    clearOutcome();
    _attempt++;
    if (paused) {
      resumeEngine();
    }
  }

  void _freeze() {
    movement.clear();
    kid?.enabled = false;
    for (final tiger in _tigers) {
      tiger.enabled = false;
    }
  }

  /// Whether a Tiger's box touched the Kid's at any moment of this frame,
  /// with both moving in a straight line from where they started
  /// ([kidFrom], [tigersFrom]) to where they are now.
  bool _caughtByTiger(Vector2? kidFrom, List<Vector2> tigersFrom) {
    final player = kid;
    if (player == null ||
        !player.isMounted ||
        isSafePosition(player.position)) {
      return false;
    }
    // Overlaps while the Kid was still safe never count: a Kid starting the
    // frame on a safe tile is only caught by where it ends up.
    final sweepFrom = kidFrom == null || isSafePosition(kidFrom)
        ? null
        : kidFrom;
    for (var i = 0; i < _tigers.length; i++) {
      final tiger = _tigers[i];
      if (tiger.isMounted &&
          sweptBoxesOverlap(
            aFrom: sweepFrom != null && i < tigersFrom.length
                ? tigersFrom[i]
                : tiger.position,
            aTo: tiger.position,
            aSize: tiger.collisionSize,
            bFrom: sweepFrom ?? player.position,
            bTo: player.position,
            bSize: player.collisionSize,
          )) {
        return true;
      }
    }
    return false;
  }
}

/// Whether two centred boxes, each moving in a straight line from its `From`
/// to its `To` centre over the same time, overlap at any moment (touching
/// edges do not count). With no movement this is a plain overlap test.
bool sweptBoxesOverlap({
  required Vector2 aFrom,
  required Vector2 aTo,
  required Vector2 aSize,
  required Vector2 bFrom,
  required Vector2 bTo,
  required Vector2 bSize,
}) {
  // B's motion relative to A, tested against A's box grown by B's.
  final axes = [
    (aFrom.x, aTo.x, bFrom.x, bTo.x, (aSize.x + bSize.x) / 2),
    (aFrom.y, aTo.y, bFrom.y, bTo.y, (aSize.y + bSize.y) / 2),
  ];
  var enter = 0.0;
  var exit = 1.0;
  for (final (a0, a1, b0, b1, half) in axes) {
    final start = b0 - a0;
    final delta = (b1 - a1) - start;
    if (delta == 0) {
      if (start.abs() >= half) return false;
      continue;
    }
    var t0 = (-half - start) / delta;
    var t1 = (half - start) / delta;
    if (t0 > t1) (t0, t1) = (t1, t0);
    if (t0 > enter) enter = t0;
    if (t1 < exit) exit = t1;
    if (enter >= exit) return false;
  }
  return true;
}
