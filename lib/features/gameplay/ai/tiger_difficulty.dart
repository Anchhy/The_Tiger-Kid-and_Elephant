import 'dart:math' as math;

import '../config/level_config.dart';
import 'tiger_brain.dart';

/// Turns a level's Tiger tuning (tiles and seconds per tile, as written in the
/// maze files) into the [TigerConfig] the Tiger AI runs on, and enforces the
/// game's fairness rules in one place.
///
/// Fairness rules:
/// * **The Kid can always walk away from a chase.** The chase speed is capped
///   at [fairChaseRatio] of the Kid's walk speed, whatever the level asks for.
///   (Level 3 asks for 0.7 s/tile, about 183 px/s, which would outrun the
///   Kid's 170 px/s walk; it is capped to 161.5 px/s, still faster than
///   Level 2's 160 px/s.)
/// * **A prowling Tiger is never faster than a chasing one.**
///
/// Detection: the Tiger notices the Kid within [alertRadiusTiles] tiles and
/// keeps chasing up to one tile further (see [TigerConfig.loseRange]).
class TigerDifficulty {
  const TigerDifficulty({
    required this.secondsPerTile,
    required this.alertRadiusTiles,
    required this.tileSize,
    required this.kidWalkSpeed,
    this.chaseSecondsPerTile,
  }) : assert(secondsPerTile > 0, 'secondsPerTile must be positive'),
       assert(tileSize > 0, 'tileSize must be positive'),
       assert(kidWalkSpeed > 0, 'kidWalkSpeed must be positive');

  /// Reads the tuning of [tiger] from a maze file.
  factory TigerDifficulty.fromObstacle(
    TigerObstacleConfig tiger, {
    required double tileSize,
    required double kidWalkSpeed,
  }) => TigerDifficulty(
    secondsPerTile: tiger.secondsPerTile,
    chaseSecondsPerTile: tiger.chaseSecondsPerTile,
    alertRadiusTiles: tiger.proximityAlertRadius,
    tileSize: tileSize,
    kidWalkSpeed: kidWalkSpeed,
  );

  /// The chase may be at most this fraction of the Kid's walk speed.
  static const fairChaseRatio = 0.95;

  /// Patrol pace from the level file.
  final double secondsPerTile;

  /// Chase pace from the level file; null uses the default chase speed.
  final double? chaseSecondsPerTile;

  /// Detection radius in tiles.
  final int alertRadiusTiles;

  final double tileSize;

  /// The Kid's walking speed in pixels per second.
  final double kidWalkSpeed;

  /// The chase speed the level asks for, before the fairness cap.
  double get requestedChaseSpeed => switch (chaseSecondsPerTile) {
    final pace? => tileSize / pace,
    null => const TigerConfig().chaseSpeed,
  };

  /// The fastest chase the Kid can still walk away from.
  double get maxFairChaseSpeed => kidWalkSpeed * fairChaseRatio;

  /// Whether the level's chase pace was slowed down to stay fair.
  bool get chaseCapped => requestedChaseSpeed > maxFairChaseSpeed;

  /// Chase speed in pixels per second, after the fairness cap.
  double get chaseSpeed => math.min(requestedChaseSpeed, maxFairChaseSpeed);

  /// Patrol speed in pixels per second, never above [chaseSpeed].
  double get prowlSpeed => math.min(tileSize / secondsPerTile, chaseSpeed);

  double get detectionRange => tileSize * alertRadiusTiles;

  double get loseRange => tileSize * (alertRadiusTiles + 1);

  TigerConfig toConfig() => TigerConfig(
    prowlSpeed: prowlSpeed,
    chaseSpeed: chaseSpeed,
    detectionRange: detectionRange,
    loseRange: loseRange,
  );
}
