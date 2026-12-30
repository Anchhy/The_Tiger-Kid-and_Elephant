import 'dart:convert';

const firstLevelId = 'level_01';
const secondLevelId = 'level_02';
const thirdLevelId = 'level_03';
const fourthLevelId = 'level_04';
const fifthLevelId = 'level_05';
const levelIds = [
  firstLevelId,
  secondLevelId,
  thirdLevelId,
  fourthLevelId,
  fifthLevelId,
];

/// Represents a discrete grid coordinate (Row, Column) on the 2D maze.
class GridCoord {
  final int row;
  final int col;

  const GridCoord(this.row, this.col);

  Map<String, dynamic> toJson() => {'row': row, 'col': col};

  factory GridCoord.fromJson(Map<String, dynamic> json) =>
      GridCoord(json['row'] as int, json['col'] as int);

  /// The four orthogonal neighbours (up, down, left, right).
  List<GridCoord> get neighbours => [
    GridCoord(row - 1, col),
    GridCoord(row + 1, col),
    GridCoord(row, col - 1),
    GridCoord(row, col + 1),
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridCoord &&
          runtimeType == other.runtimeType &&
          row == other.row &&
          col == other.col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '(R$row, C$col)';
}

/// Tile types used in the maze layouts.
enum MazeTileType {
  wall, // '#' Impassable village fence/hedge (FR-PM-02)
  openPath, // '.' Immediately walkable dirt path
  hiddenPath, // '.' Path obscured by vines/fog until unlocked (FR-MZ-02)
  tutorialSafeZone, // Protected starting corridor inaccessible to Tiger (FR-LV-03)
  safeAlcove, // Waiting alcove outside Tiger patrol loop (FR-TG-04)
  kidSpawn, // 'K' Player starting position (FR-PM-01)
  puzzleGate, // 'G1'..'G3' Locked Khmer word checkpoint (FR-KP-01)
  tigerSpawn, // 'T' Tiger patrol starting point (FR-TG-01)
  minorBranchBonus, // 'D' Dead-end alcove holding bonus hint scroll
  elephantGoal, // 'E' Sanctuary destination triggering Victory (FR-MZ-05)
}

/// Defines a Khmer Word Puzzle Gate and the route tiles it unlocks (FR-KP-01..03, FR-MZ-03).
class KhmerPuzzleGateConfig {
  final String gateId;
  final GridCoord location;
  final List<String> targetTiles; // Ordered Khmer character tiles to pair
  final String formedWord; // Validated Khmer word (HarfBuzz rendered)
  final String transliteration;
  final String englishMeaning;
  final String visualCueAsset; // Kid-friendly illustration asset key
  final List<String> distractorTiles; // Incorrect tiles mixed into the overlay
  final List<GridCoord> tilesToReveal; // Route segment unlocked upon solving

  const KhmerPuzzleGateConfig({
    required this.gateId,
    required this.location,
    required this.targetTiles,
    required this.formedWord,
    required this.transliteration,
    required this.englishMeaning,
    required this.visualCueAsset,
    required this.distractorTiles,
    required this.tilesToReveal,
  });

  factory KhmerPuzzleGateConfig.fromJson(Map<String, dynamic> json) =>
      KhmerPuzzleGateConfig(
        gateId: json['gateId'] as String,
        location: GridCoord.fromJson(_map(json['location'])),
        targetTiles: _strings(json['targetTiles']),
        formedWord: json['formedWord'] as String,
        transliteration: json['transliteration'] as String,
        englishMeaning: json['englishMeaning'] as String,
        visualCueAsset: json['visualCueAsset'] as String,
        distractorTiles: _strings(json['distractorTiles']),
        tilesToReveal: _coords(json['tilesToReveal']),
      );

  /// Returns shuffled/combined tile options for the UI overlay.
  List<String> get allTileOptions => [...targetTiles, ...distractorTiles];

  Map<String, dynamic> toJson() => {
    'gateId': gateId,
    'location': location.toJson(),
    'targetTiles': targetTiles,
    'formedWord': formedWord,
    'transliteration': transliteration,
    'englishMeaning': englishMeaning,
    'visualCueAsset': visualCueAsset,
    'distractorTiles': distractorTiles,
    'tilesToReveal': tilesToReveal.map((c) => c.toJson()).toList(),
  };
}

/// Defines Tiger obstacle spawn, patrol loop, and safety parameters (FR-TG-01..04).
class TigerObstacleConfig {
  final String tigerId;
  final GridCoord spawnLocation;
  final List<GridCoord> patrolWaypoints; // Clockwise rectangular loop
  final double secondsPerTile; // Slow pace for Level 1 (1.2s / tile)

  /// Chase pace in seconds per tile. Null keeps the default Tiger chase speed.
  /// Keep it slower than the Kid's walk (0.75 s / tile) so the Kid can escape.
  final double? chaseSecondsPerTile;
  final int proximityAlertRadius; // Triggers paw-print/audio warning (FR-TG-02)
  final double
  puzzleTimeSpeedMultiplier; // 0.0 = paused in safe alcove / slow step (FR-TG-04)

  const TigerObstacleConfig({
    required this.tigerId,
    required this.spawnLocation,
    required this.patrolWaypoints,
    required this.secondsPerTile,
    this.chaseSecondsPerTile,
    required this.proximityAlertRadius,
    required this.puzzleTimeSpeedMultiplier,
  });

  factory TigerObstacleConfig.fromJson(Map<String, dynamic> json) =>
      TigerObstacleConfig(
        tigerId: json['tigerId'] as String,
        spawnLocation: GridCoord.fromJson(_map(json['spawnLocation'])),
        patrolWaypoints: _coords(json['patrolWaypoints']),
        secondsPerTile: (json['secondsPerTile'] as num).toDouble(),
        chaseSecondsPerTile: (json['chaseSecondsPerTile'] as num?)?.toDouble(),
        proximityAlertRadius: json['proximityAlertRadius'] as int,
        puzzleTimeSpeedMultiplier: (json['puzzleTimeSpeedMultiplier'] as num)
            .toDouble(),
      );

  Map<String, dynamic> toJson() => {
    'tigerId': tigerId,
    'spawnLocation': spawnLocation.toJson(),
    'patrolWaypoints': patrolWaypoints.map((c) => c.toJson()).toList(),
    'secondsPerTile': secondsPerTile,
    if (chaseSecondsPerTile != null) 'chaseSecondsPerTile': chaseSecondsPerTile,
    'proximityAlertRadius': proximityAlertRadius,
    'puzzleTimeSpeedMultiplier': puzzleTimeSpeedMultiplier,
  };
}

/// Defines guided onboarding triggers for Level 1 (FR-LV-03).
class OnboardingStepConfig {
  final int stepOrder;
  final GridCoord triggerCoord;
  final String titleKey;
  final String instructionKey;
  final bool highlightFirstMatchingPair;

  const OnboardingStepConfig({
    required this.stepOrder,
    required this.triggerCoord,
    required this.titleKey,
    required this.instructionKey,
    this.highlightFirstMatchingPair = false,
  });

  factory OnboardingStepConfig.fromJson(Map<String, dynamic> json) =>
      OnboardingStepConfig(
        stepOrder: json['stepOrder'] as int,
        triggerCoord: GridCoord.fromJson(_map(json['triggerCoord'])),
        titleKey: json['titleKey'] as String,
        instructionKey: json['instructionKey'] as String,
        highlightFirstMatchingPair:
            json['highlightFirstMatchingPair'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
    'stepOrder': stepOrder,
    'triggerCoord': triggerCoord.toJson(),
    'titleKey': titleKey,
    'instructionKey': instructionKey,
    'highlightFirstMatchingPair': highlightFirstMatchingPair,
  };
}

/// Complete Level Configuration Model (NFR-10 Data-Driven Design).
class LevelConfig {
  final int levelNumber;
  final String levelNameEn;
  final String levelNameKm;
  final bool unlockedByDefault;
  final int rows;
  final int cols;
  final List<List<String>> rawAsciiGrid;
  final GridCoord kidSpawn;
  final GridCoord elephantGoal;
  final List<GridCoord> tutorialSafeZone;
  final List<GridCoord> safeWaitingAlcoves;
  final GridCoord minorBranchRewardCoord;
  final int initialHintsAvailable;
  final List<KhmerPuzzleGateConfig> puzzleGates;
  final List<TigerObstacleConfig> tigers;
  final List<OnboardingStepConfig> onboardingSteps;

  const LevelConfig({
    required this.levelNumber,
    required this.levelNameEn,
    required this.levelNameKm,
    required this.unlockedByDefault,
    required this.rows,
    required this.cols,
    required this.rawAsciiGrid,
    required this.kidSpawn,
    required this.elephantGoal,
    required this.tutorialSafeZone,
    required this.safeWaitingAlcoves,
    required this.minorBranchRewardCoord,
    required this.initialHintsAvailable,
    required this.puzzleGates,
    required this.tigers,
    required this.onboardingSteps,
  });

  /// Reads a level written by [toJson], as stored in `assets/data/mazes/`.
  ///
  /// Throws a [FormatException] when a field is missing or has the wrong
  /// type. Call [validateMaze] to check the layout itself.
  factory LevelConfig.fromJson(Map<String, dynamic> json) {
    try {
      final grid = [
        for (final row in json['rawAsciiGrid'] as List) _strings(row),
      ];
      return LevelConfig(
        levelNumber: json['levelNumber'] as int,
        levelNameEn: json['levelNameEn'] as String,
        levelNameKm: json['levelNameKm'] as String,
        unlockedByDefault: json['unlockedByDefault'] as bool,
        rows: json['rows'] as int,
        cols: json['cols'] as int,
        rawAsciiGrid: grid,
        kidSpawn: GridCoord.fromJson(_map(json['kidSpawn'])),
        elephantGoal: GridCoord.fromJson(_map(json['elephantGoal'])),
        tutorialSafeZone: _coords(json['tutorialSafeZone']),
        safeWaitingAlcoves: _coords(json['safeWaitingAlcoves']),
        minorBranchRewardCoord: GridCoord.fromJson(
          _map(json['minorBranchRewardCoord']),
        ),
        initialHintsAvailable: json['initialHintsAvailable'] as int,
        puzzleGates: [
          for (final gate in json['puzzleGates'] as List)
            KhmerPuzzleGateConfig.fromJson(_map(gate)),
        ],
        tigers: [
          for (final tiger in json['tigers'] as List)
            TigerObstacleConfig.fromJson(_map(tiger)),
        ],
        onboardingSteps: [
          for (final step in json['onboardingSteps'] as List? ?? const [])
            OnboardingStepConfig.fromJson(_map(step)),
        ],
      );
    } on TypeError catch (error) {
      throw FormatException('Invalid level data: $error');
    }
  }

  /// Cells the Tiger may not enter and where it cannot catch the Kid: the
  /// tutorial safe zone and the safe waiting alcoves.
  Set<GridCoord> get safeCells => {...tutorialSafeZone, ...safeWaitingAlcoves};

  /// Check geometry and each successive path before Flame creates the scene.
  void validateMaze() {
    if (rows < 3 ||
        cols < 3 ||
        rawAsciiGrid.length != rows ||
        rawAsciiGrid.any((row) => row.length != cols)) {
      throw const FormatException('Invalid maze dimensions');
    }

    bool open(GridCoord cell) =>
        cell.row > 0 &&
        cell.row < rows - 1 &&
        cell.col > 0 &&
        cell.col < cols - 1 &&
        rawAsciiGrid[cell.row][cell.col] != '#';

    final markers = <String, GridCoord>{};
    for (final (r, row) in rawAsciiGrid.indexed) {
      for (final (c, token) in row.indexed) {
        if (token == '#') continue;
        final cell = GridCoord(r, c);
        if (!open(cell)) throw FormatException('Open boundary at $cell');
        if (token == '.' || token == 'D') continue;
        if (markers.containsKey(token)) {
          throw FormatException('Duplicate marker $token');
        }
        markers[token] = cell;
      }
    }
    if (markers.remove('K') != kidSpawn ||
        markers.remove('E') != elephantGoal ||
        tigers.isEmpty ||
        puzzleGates.isEmpty) {
      throw const FormatException('Invalid maze objectives');
    }
    final locked = <GridCoord>{};
    for (final gate in puzzleGates) {
      if (markers.remove(gate.gateId) != gate.location ||
          gate.tilesToReveal.any((cell) => !open(cell) || !locked.add(cell))) {
        throw FormatException('Invalid gate ${gate.gateId}');
      }
    }
    if (markers.remove('T') != tigers.first.spawnLocation ||
        markers.isNotEmpty ||
        locked.contains(kidSpawn)) {
      throw const FormatException('Invalid maze markers');
    }
    final safe = safeCells;
    if (safe.any((cell) => !open(cell))) {
      throw const FormatException('Safe cell outside the open maze');
    }
    for (final tiger in tigers) {
      final route = [tiger.spawnLocation, ...tiger.patrolWaypoints];
      if (tiger.secondsPerTile <= 0 ||
          (tiger.chaseSecondsPerTile ?? 1) <= 0 ||
          tiger.patrolWaypoints.isEmpty ||
          route.any((cell) => !open(cell) || locked.contains(cell))) {
        throw FormatException('Invalid patrol ${tiger.tigerId}');
      }
      // Each leg (spawn to first waypoint, then around the loop) is a
      // straight corridor the Tiger may walk.
      for (var i = 0; i < route.length; i++) {
        final from = route[i];
        final to = route[i == route.length - 1 ? 1 : i + 1];
        if (from.row != to.row && from.col != to.col) {
          throw FormatException('Diagonal patrol leg in ${tiger.tigerId}');
        }
        final steps = (to.row - from.row).abs() + (to.col - from.col).abs();
        for (var t = 0; t <= steps; t++) {
          final cell = GridCoord(
            from.row + (to.row - from.row).sign * t,
            from.col + (to.col - from.col).sign * t,
          );
          if (!open(cell) || locked.contains(cell) || safe.contains(cell)) {
            throw FormatException('Blocked patrol leg in ${tiger.tigerId}');
          }
        }
      }
    }

    void requirePath(GridCoord target) {
      final seen = {kidSpawn};
      final pending = [kidSpawn];
      while (pending.isNotEmpty) {
        final cell = pending.removeLast();
        if (cell == target) return;
        for (final next in cell.neighbours) {
          if (open(next) && !locked.contains(next) && seen.add(next)) {
            pending.add(next);
          }
        }
      }
      throw FormatException('Unreachable objective $target');
    }

    for (final gate in puzzleGates) {
      requirePath(gate.location);
      locked.removeAll(gate.tilesToReveal);
    }
    requirePath(elephantGoal);
  }

  /// Parses the 9x9 grid into typed [MazeTileType] cells for Flame rendering & collision.
  List<List<MazeTileType>> buildTypedGrid() {
    final Set<GridCoord> initiallyHidden = {
      for (final gate in puzzleGates) ...gate.tilesToReveal,
    };

    return List.generate(rows, (r) {
      return List.generate(cols, (c) {
        final coord = GridCoord(r, c);
        final token = rawAsciiGrid[r][c];

        if (token == '#') return MazeTileType.wall;
        if (token == 'K') return MazeTileType.kidSpawn;
        if (token == 'E') return MazeTileType.elephantGoal;
        if (token == 'T') return MazeTileType.tigerSpawn;
        if (token == 'D') return MazeTileType.minorBranchBonus;
        if (token.startsWith('G')) return MazeTileType.puzzleGate;

        if (tutorialSafeZone.contains(coord)) {
          return MazeTileType.tutorialSafeZone;
        }
        if (safeWaitingAlcoves.contains(coord)) {
          return MazeTileType.safeAlcove;
        }
        if (initiallyHidden.contains(coord)) {
          return MazeTileType.hiddenPath;
        }
        return MazeTileType.openPath;
      });
    });
  }

  /// Calculates 1-3 star rating upon reaching the Elephant (FR-LV-02).
  int calculateStars({required int wrongAttempts, required int hintsUsed}) {
    if (wrongAttempts == 0 && hintsUsed == 0) return 3;
    if (wrongAttempts <= 2 && hintsUsed <= 1) return 2;
    return 1;
  }

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  Map<String, dynamic> toJson() => {
    'levelNumber': levelNumber,
    'levelNameEn': levelNameEn,
    'levelNameKm': levelNameKm,
    'unlockedByDefault': unlockedByDefault,
    'rows': rows,
    'cols': cols,
    'rawAsciiGrid': rawAsciiGrid,
    'kidSpawn': kidSpawn.toJson(),
    'elephantGoal': elephantGoal.toJson(),
    'tutorialSafeZone': tutorialSafeZone.map((c) => c.toJson()).toList(),
    'safeWaitingAlcoves': safeWaitingAlcoves.map((c) => c.toJson()).toList(),
    'minorBranchRewardCoord': minorBranchRewardCoord.toJson(),
    'initialHintsAvailable': initialHintsAvailable,
    'puzzleGates': puzzleGates.map((g) => g.toJson()).toList(),
    'tigers': tigers.map((t) => t.toJson()).toList(),
    'onboardingSteps': onboardingSteps.map((s) => s.toJson()).toList(),
  };
}

Map<String, dynamic> _map(Object? value) => value as Map<String, dynamic>;

List<String> _strings(Object? value) => [
  for (final item in value as List) item as String,
];

List<GridCoord> _coords(Object? value) => [
  for (final item in value as List) GridCoord.fromJson(_map(item)),
];
