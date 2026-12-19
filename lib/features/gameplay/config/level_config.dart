import 'dart:convert';

const firstLevelId = 'level_01';
const secondLevelId = 'level_02';
const levelIds = [
  firstLevelId,
  secondLevelId,
  'level_03',
  'level_04',
  'level_05',
];

/// Represents a discrete grid coordinate (Row, Column) on the 2D maze.
class GridCoord {
  final int row;
  final int col;

  const GridCoord(this.row, this.col);

  Map<String, dynamic> toJson() => {'row': row, 'col': col};

  factory GridCoord.fromJson(Map<String, dynamic> json) =>
      GridCoord(json['row'] as int, json['col'] as int);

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

/// Tile types used in the 9x9 Level 1 maze layout.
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
  final int proximityAlertRadius; // Triggers paw-print/audio warning (FR-TG-02)
  final double
  puzzleTimeSpeedMultiplier; // 0.0 = paused in safe alcove / slow step (FR-TG-04)

  const TigerObstacleConfig({
    required this.tigerId,
    required this.spawnLocation,
    required this.patrolWaypoints,
    required this.secondsPerTile,
    required this.proximityAlertRadius,
    required this.puzzleTimeSpeedMultiplier,
  });

  Map<String, dynamic> toJson() => {
    'tigerId': tigerId,
    'spawnLocation': spawnLocation.toJson(),
    'patrolWaypoints': patrolWaypoints.map((c) => c.toJson()).toList(),
    'secondsPerTile': secondsPerTile,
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
    for (final tiger in tigers) {
      if (tiger.secondsPerTile <= 0 ||
          tiger.patrolWaypoints.isEmpty ||
          [
            tiger.spawnLocation,
            ...tiger.patrolWaypoints,
          ].any((cell) => !open(cell) || locked.contains(cell))) {
        throw FormatException('Invalid patrol ${tiger.tigerId}');
      }
    }

    void requirePath(GridCoord target) {
      final seen = {kidSpawn};
      final pending = [kidSpawn];
      while (pending.isNotEmpty) {
        final cell = pending.removeLast();
        if (cell == target) return;
        for (final next in [
          GridCoord(cell.row - 1, cell.col),
          GridCoord(cell.row + 1, cell.col),
          GridCoord(cell.row, cell.col - 1),
          GridCoord(cell.row, cell.col + 1),
        ]) {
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

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert({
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
  });
}

/// ============================================================================
/// LEVEL 1 INSTANCE: "VILLAGE TRAIL" (9x9 GRID)
/// ============================================================================
const LevelConfig level1VillageTrailConfig = LevelConfig(
  levelNumber: 1,
  levelNameEn: 'Village Trail',
  levelNameKm: 'ផ្លូវលំក្នុងភូមិ',
  unlockedByDefault: true, // FR-LV-01
  rows: 9,
  cols: 9,

  // Visual 9x9 Maze Blueprint (R0..R8, C0..C8)
  rawAsciiGrid: [
    ['#', '#', '#', '#', '#', '#', '#', '#', '#'], // R0
    ['#', 'K', '.', 'G1', '.', '.', '.', 'D', '#'], // R1
    ['#', '#', '#', '#', '#', '.', '#', '#', '#'], // R2
    ['#', '.', '.', '.', '.', '.', '#', '#', '#'], // R3
    ['#', '.', '#', '#', '.', '#', '#', '#', '#'], // R4
    ['#', 'T', '.', '.', '.', '.', 'G2', '.', '#'], // R5
    ['#', '#', '#', '#', '#', '#', '#', '.', '#'], // R6
    ['#', '#', '#', '#', 'E', '.', 'G3', '.', '#'], // R7
    ['#', '#', '#', '#', '#', '#', '#', '#', '#'], // R8
  ],

  kidSpawn: GridCoord(1, 1),
  elephantGoal: GridCoord(7, 4),

  // Protected Tutorial Safe Zone inaccessible to Tiger (FR-LV-03)
  tutorialSafeZone: [GridCoord(1, 1), GridCoord(1, 2)],

  // Safe Waiting Alcoves positioned 1 tile outside the Tiger patrol loop (FR-TG-04)
  safeWaitingAlcoves: [GridCoord(3, 5), GridCoord(5, 5)],

  // Minor branch dead end holding an optional bonus hint scroll
  minorBranchRewardCoord: GridCoord(1, 7),
  initialHintsAvailable: 2,

  // 3 Khmer Word Puzzle Gates (Basic consonants + simple dependent vowels)
  puzzleGates: [
    KhmerPuzzleGateConfig(
      gateId: 'G1',
      location: GridCoord(1, 3),
      targetTiles: ['ត', 'ា'],
      formedWord: 'តា',
      transliteration: 'Ta',
      englishMeaning: 'Grandfather',
      visualCueAsset: 'assets/images/cues/cue_grandfather.png',
      distractorTiles: ['ិ', 'ុ'],
      tilesToReveal: [
        GridCoord(1, 4),
        GridCoord(1, 5),
        GridCoord(1, 6),
        GridCoord(1, 7),
        GridCoord(2, 5),
      ],
    ),
    KhmerPuzzleGateConfig(
      gateId: 'G2',
      location: GridCoord(5, 6),
      targetTiles: ['ដ', 'ៃ'],
      formedWord: 'ដៃ',
      transliteration: 'Dai',
      englishMeaning: 'Hand',
      visualCueAsset: 'assets/images/cues/cue_hand.png',
      distractorTiles: ['ា', 'ូ'],
      tilesToReveal: [GridCoord(5, 7), GridCoord(6, 7), GridCoord(7, 7)],
    ),
    KhmerPuzzleGateConfig(
      gateId: 'G3',
      location: GridCoord(7, 6),
      targetTiles: ['គ', 'ោ'],
      formedWord: 'គោ',
      transliteration: 'Ko',
      englishMeaning: 'Cow',
      visualCueAsset: 'assets/images/cues/cue_cow.png',
      distractorTiles: ['ៅ', 'េ'],
      tilesToReveal: [
        GridCoord(7, 5),
        GridCoord(7, 4), // Reveals final sanctuary approach to Elephant
      ],
    ),
  ],

  // Single slow-patrolling Tiger on a 10-tile clockwise loop
  tigers: [
    TigerObstacleConfig(
      tigerId: 'T1_VILLAGE',
      spawnLocation: GridCoord(5, 1),
      patrolWaypoints: [
        GridCoord(5, 1),
        GridCoord(3, 1),
        GridCoord(3, 4),
        GridCoord(5, 4),
      ],
      secondsPerTile: 1.2,
      proximityAlertRadius: 2,
      puzzleTimeSpeedMultiplier:
          0.0, // Fair pause while young learner solves gate
    ),
  ],

  // Guided Level 1 Onboarding Walkthrough (FR-LV-03)
  onboardingSteps: [
    OnboardingStepConfig(
      stepOrder: 1,
      triggerCoord: GridCoord(1, 1),
      titleKey: 'tutorial_move_title',
      instructionKey: 'tutorial_move_desc',
    ),
    OnboardingStepConfig(
      stepOrder: 2,
      triggerCoord: GridCoord(1, 3),
      titleKey: 'tutorial_puzzle_title',
      instructionKey: 'tutorial_puzzle_desc',
      highlightFirstMatchingPair: true,
    ),
    OnboardingStepConfig(
      stepOrder: 3,
      triggerCoord: GridCoord(3, 5),
      titleKey: 'tutorial_tiger_title',
      instructionKey: 'tutorial_tiger_desc',
    ),
    OnboardingStepConfig(
      stepOrder: 4,
      triggerCoord: GridCoord(7, 4),
      titleKey: 'tutorial_victory_title',
      instructionKey: 'tutorial_victory_desc',
    ),
  ],
);

/// ============================================================================
/// LEVEL 2 INSTANCE: "RIVER CROSSING" (9x9 GRID)
/// ============================================================================
const LevelConfig level2RiverCrossingConfig = LevelConfig(
  levelNumber: 2,
  levelNameEn: 'River Crossing',
  levelNameKm: 'ឆ្លងទន្លេ',
  unlockedByDefault: false, // Locked until Level 1 is completed
  rows: 9,
  cols: 9,

  // Visual 9x9 Maze Blueprint (R0..R8, C0..C8)
  // Tiger (T) patrols a large rectangular "river" loop: R3 and R5.
  // Player (K) must cross the river using gates as bridges.
  rawAsciiGrid: [
    ['#', '#', '#', '#', '#', '#', '#', '#', '#'], // R0
    ['#', 'K', '.', 'G1', '#', 'D', '#', '#', '#'], // R1 (Spawn & Safe zone)
    [
      '#',
      '.',
      '#',
      '.',
      '#',
      '.',
      '#',
      '#',
      '#',
    ], // R2 (Upper river bank & alcoves)
    ['#', '.', '.', '.', '.', '.', '.', 'T', '#'], // R3 (River top loop)
    ['#', '.', '#', '#', '#', '#', '#', '.', '#'], // R4 (Center island)
    ['#', '.', '.', '.', '.', '.', '.', '.', '#'], // R5 (River bottom loop)
    [
      '#',
      '.',
      '#',
      'G2',
      '.',
      'G3',
      '#',
      '.',
      '#',
    ], // R6 (Lower river bank & alcoves)
    ['#', '#', '#', '#', '#', '.', '.', 'E', '#'], // R7 (Goal path)
    ['#', '#', '#', '#', '#', '#', '#', '#', '#'], // R8
  ],

  kidSpawn: GridCoord(1, 1),
  elephantGoal: GridCoord(7, 7),

  // Completely protected starting area
  tutorialSafeZone: [GridCoord(1, 1), GridCoord(1, 2)],

  // Dead ends outside the Tiger patrol loop where the kid can wait safely
  safeWaitingAlcoves: [GridCoord(2, 1), GridCoord(6, 1), GridCoord(6, 7)],

  // Optional risky branch to grab a hint scroll
  minorBranchRewardCoord: GridCoord(1, 5),
  initialHintsAvailable: 2,

  puzzleGates: [
    KhmerPuzzleGateConfig(
      gateId: 'G1',
      location: GridCoord(1, 3),
      targetTiles: ['ទ', 'ឹក'],
      formedWord: 'ទឹក',
      transliteration: 'Tuek',
      englishMeaning: 'Water',
      visualCueAsset: 'assets/images/cues/cue_water.png',
      distractorTiles: ['ម', 'ី'],
      tilesToReveal: [
        GridCoord(2, 3), // Unlocks access into the river
      ],
    ),
    KhmerPuzzleGateConfig(
      gateId: 'G2',
      location: GridCoord(6, 3),
      targetTiles: ['ដ', 'ី'],
      formedWord: 'ដី',
      transliteration: 'Dei',
      englishMeaning: 'Dirt/Earth',
      visualCueAsset: 'assets/images/cues/cue_dirt.png',
      distractorTiles: ['ា', 'ោ'],
      tilesToReveal: [
        GridCoord(6, 4), // Unlocks horizontal bridge to G3
      ],
    ),
    KhmerPuzzleGateConfig(
      gateId: 'G3',
      location: GridCoord(6, 5),
      targetTiles: ['ត្រ', 'ី'],
      formedWord: 'ត្រី',
      transliteration: 'Trey',
      englishMeaning: 'Fish',
      visualCueAsset: 'assets/images/cues/cue_fish.png',
      distractorTiles: ['ខ', 'ួ'],
      tilesToReveal: [
        GridCoord(7, 5),
        GridCoord(7, 6), // Unlocks final path to the Elephant
      ],
    ),
  ],

  // Faster tiger on a massive rectangular loop forcing the player to use alcoves
  tigers: [
    TigerObstacleConfig(
      tigerId: 'T2_RIVER',
      spawnLocation: GridCoord(3, 7),
      patrolWaypoints: [
        GridCoord(3, 7),
        GridCoord(5, 7),
        GridCoord(5, 1),
        GridCoord(3, 1),
      ],
      secondsPerTile: 0.9, // 25% faster than Level 1
      proximityAlertRadius: 2,
      puzzleTimeSpeedMultiplier: 0.0,
    ),
  ],

  onboardingSteps: [
    OnboardingStepConfig(
      stepOrder: 1,
      triggerCoord: GridCoord(1, 1),
      titleKey: 'tutorial_level2_title',
      instructionKey: 'tutorial_level2_desc',
    ),
  ],
);
