import 'package:flutter/foundation.dart';

import '../../gameplay/config/level_config.dart';
import '../../gameplay/maze_brush.dart';
import '../../khmer_puzzle/integration/puzzle_assignment.dart';
import '../../khmer_puzzle/models/puzzle_enums.dart';
import '../../khmer_puzzle/models/vocabulary_item.dart';
import '../../level_updates/models/level_package.dart';

export '../../gameplay/maze_brush.dart';

/// Manages the mutable visual level editor workspace with Undo / Redo history.
class AdminEditorController extends ChangeNotifier {
  AdminEditorController({required LevelPackage initialPackage})
    : _current = initialPackage {
    if (_current.maze.puzzleGates.isNotEmpty) {
      _selectedGateId = _current.maze.puzzleGates.first.gateId;
    }
  }

  static const int maxHistoryDepth = 50;

  LevelPackage _current;
  int _loadRevision = 0;
  int get loadRevision => _loadRevision;
  final List<LevelPackage> _undoStack = [];
  final List<LevelPackage> _redoStack = [];

  MazeBrushTool _activeTool = MazeBrushTool.wall;
  String _selectedGateId = 'G1';

  LevelPackage get package => _current;
  MazeBrushTool get activeTool => _activeTool;
  String get selectedGateId => _selectedGateId;

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  /// Creates a clean starter [LevelPackage] for any `levelNumber` and grid size.
  static LevelPackage createBlankLevel({
    required int levelNumber,
    int rows = 9,
    int cols = 9,
    String titleEn = 'New Angkor Trail',
    String titleKm = 'ផ្លូវអង្គរថ្មី',
  }) {
    final levelId = 'level_${levelNumber.toString().padLeft(2, '0')}';
    final grid = List.generate(
      rows,
      (r) => List.generate(
        cols,
        (c) => (r == 0 || r == rows - 1 || c == 0 || c == cols - 1) ? '#' : '.',
      ),
    );
    grid[1][1] = 'K';
    grid[1][3] = 'G1';
    grid[rows - 2][cols - 2] = 'E';
    grid[3][cols - 2] = 'T';

    final maze = LevelConfig(
      levelNumber: levelNumber,
      levelNameEn: titleEn,
      levelNameKm: titleKm,
      unlockedByDefault: levelNumber == 1,
      rows: rows,
      cols: cols,
      rawAsciiGrid: grid,
      kidSpawn: const GridCoord(1, 1),
      elephantGoal: GridCoord(rows - 2, cols - 2),
      tutorialSafeZone: const [GridCoord(1, 1), GridCoord(1, 2)],
      safeWaitingAlcoves: const [GridCoord(2, 2)],
      minorBranchRewardCoord: GridCoord(1, cols - 2),
      initialHintsAvailable: 2,
      puzzleGates: [
        KhmerPuzzleGateConfig(
          gateId: 'G1',
          location: const GridCoord(1, 3),
          targetTiles: const ['ភ្ន', 'ំ'],
          formedWord: 'ភ្នំ',
          transliteration: 'Phnom',
          englishMeaning: 'Mountain',
          visualCueAsset: 'assets/images/vocabulary/mountain.png',
          distractorTiles: const ['ា', 'ោ'],
          tilesToReveal: const [GridCoord(1, 4)],
        ),
      ],
      tigers: [
        TigerObstacleConfig(
          tigerId: 'T${levelNumber}_MAIN',
          spawnLocation: GridCoord(3, cols - 2),
          patrolWaypoints: [
            GridCoord(3, cols - 2),
            const GridCoord(3, 3),
            const GridCoord(4, 3),
            GridCoord(4, cols - 2),
          ],
          secondsPerTile: 0.9,
          chaseSecondsPerTile: 0.8,
          proximityAlertRadius: 2,
          puzzleTimeSpeedMultiplier: 0.0,
        ),
      ],
      onboardingSteps: const [],
    );

    return LevelPackage(
      levelId: levelId,
      version: 1,
      status: LevelPublicationStatus.draft,
      metadata: LevelMetadata(
        descriptionKm: titleKm,
        descriptionEn: titleEn,
        difficulty: PuzzleDifficulty.medium,
        initialLives: 1,
        scoreSettings: LevelScoreSettings.forDifficulty(
          PuzzleDifficulty.medium,
        ),
        visual: LevelVisualConfig.defaultsForLevel(levelNumber),
      ),
      maze: maze,
      gateAssignments: [
        PuzzleAssignment(
          levelId: levelId,
          gateId: 'G1',
          order: 1,
          puzzleType: PuzzleType.shortWordBuilding,
          difficulty: PuzzleDifficulty.medium,
          category: 'nature',
          targetVocabularyId: 'mountain',
        ),
      ],
    );
  }

  void selectTool(MazeBrushTool tool) {
    if (_activeTool == tool) return;
    _activeTool = tool;
    notifyListeners();
  }

  void selectGateId(String gateId) {
    if (_selectedGateId == gateId) return;
    _selectedGateId = gateId;
    notifyListeners();
  }

  /// Loads a different [LevelPackage] and resets Undo/Redo history.
  void loadPackage(LevelPackage next) {
    _current = next;
    _loadRevision++;
    _undoStack.clear();
    _redoStack.clear();
    if (next.maze.puzzleGates.isNotEmpty) {
      _selectedGateId = next.maze.puzzleGates.first.gateId;
    }
    notifyListeners();
  }

  void _commit(LevelPackage updated) {
    if (updated.toCanonicalJson() == _current.toCanonicalJson()) return;
    _undoStack.add(_current);
    if (_undoStack.length > maxHistoryDepth) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _current = updated;
    notifyListeners();
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_current);
    _current = _undoStack.removeLast();
    notifyListeners();
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_current);
    _current = _redoStack.removeLast();
    notifyListeners();
  }

  /// Clears interior maze tiles while preserving closed perimeter walls and key actors.
  void clearMaze() {
    final cleared =
        createBlankLevel(
          levelNumber: _current.maze.levelNumber,
          rows: _current.maze.rows,
          cols: _current.maze.cols,
          titleEn: _current.maze.levelNameEn,
          titleKm: _current.maze.levelNameKm,
        ).copyWith(
          version: _current.version,
          status: LevelPublicationStatus.draft,
          metadata: _current.metadata,
          customVocabulary: _current.customVocabulary,
        );
    _selectedGateId = 'G1';
    _commit(cleared);
  }

  /// Resizes the grid between 7x7 and 13x13 while keeping closed boundaries.
  void resizeGrid(int newRows, int newCols) {
    if (newRows < 5 || newRows > 15 || newCols < 5 || newCols > 15) return;
    if (newRows == _current.maze.rows && newCols == _current.maze.cols) return;
    final fresh =
        createBlankLevel(
          levelNumber: _current.maze.levelNumber,
          rows: newRows,
          cols: newCols,
          titleEn: _current.maze.levelNameEn,
          titleKm: _current.maze.levelNameKm,
        ).copyWith(
          version: _current.version,
          status: LevelPublicationStatus.draft,
          metadata: _current.metadata,
          customVocabulary: _current.customVocabulary,
        );
    _selectedGateId = 'G1';
    _commit(fresh);
  }

  /// Applies the currently selected [MazeBrushTool] at `(row, col)`.
  void paintCell(int row, int col) {
    final maze = _current.maze;
    final isBoundary =
        row == 0 || row == maze.rows - 1 || col == 0 || col == maze.cols - 1;
    // Outer perimeter must always stay walled (`#`) for valid mazes.
    if (isBoundary && _activeTool != MazeBrushTool.wall) return;

    final target = GridCoord(row, col);
    final grid = [for (final r in maze.rawAsciiGrid) List<String>.of(r)];
    var kidSpawn = maze.kidSpawn;
    var elephantGoal = maze.elephantGoal;
    var bonusCoord = maze.minorBranchRewardCoord;
    final tutorialSafe = List<GridCoord>.of(maze.tutorialSafeZone);
    final safeAlcoves = List<GridCoord>.of(maze.safeWaitingAlcoves);
    var gates = List<KhmerPuzzleGateConfig>.of(maze.puzzleGates);
    var assignments = List<PuzzleAssignment>.of(_current.gateAssignments);
    final tigers = List<TigerObstacleConfig>.of(maze.tigers);

    void clearTokenIfSpecial(int r, int c) {
      final tok = grid[r][c];
      if (tok.startsWith('G')) {
        gates = gates.where((g) => g.gateId != tok).toList();
        assignments = assignments.where((a) => a.gateId != tok).toList();
      }
      safeAlcoves.remove(GridCoord(r, c));
      tutorialSafe.remove(GridCoord(r, c));
      gates = [
        for (final g in gates)
          KhmerPuzzleGateConfig(
            gateId: g.gateId,
            location: g.location,
            targetTiles: g.targetTiles,
            formedWord: g.formedWord,
            transliteration: g.transliteration,
            englishMeaning: g.englishMeaning,
            visualCueAsset: g.visualCueAsset,
            distractorTiles: g.distractorTiles,
            tilesToReveal: g.tilesToReveal
                .where((cell) => cell != GridCoord(r, c))
                .toList(),
          ),
      ];
    }

    switch (_activeTool) {
      case MazeBrushTool.wall:
        if (target == kidSpawn ||
            target == elephantGoal ||
            (tigers.isNotEmpty && target == tigers.first.spawnLocation)) {
          return;
        }
        clearTokenIfSpecial(row, col);
        grid[row][col] = '#';

      case MazeBrushTool.openPath:
        if (target == kidSpawn ||
            target == elephantGoal ||
            (tigers.isNotEmpty && target == tigers.first.spawnLocation)) {
          return;
        }
        clearTokenIfSpecial(row, col);
        grid[row][col] = '.';

      case MazeBrushTool.kidSpawn:
        clearTokenIfSpecial(row, col);
        if (grid[kidSpawn.row][kidSpawn.col] == 'K') {
          grid[kidSpawn.row][kidSpawn.col] = '.';
        }
        grid[row][col] = 'K';
        kidSpawn = target;
        if (!tutorialSafe.contains(target)) tutorialSafe.insert(0, target);

      case MazeBrushTool.elephantGoal:
        clearTokenIfSpecial(row, col);
        if (grid[elephantGoal.row][elephantGoal.col] == 'E') {
          grid[elephantGoal.row][elephantGoal.col] = '.';
        }
        grid[row][col] = 'E';
        elephantGoal = target;

      case MazeBrushTool.tigerSpawn:
        clearTokenIfSpecial(row, col);
        if (tigers.isNotEmpty) {
          final prev = tigers.first.spawnLocation;
          if (grid[prev.row][prev.col] == 'T') {
            grid[prev.row][prev.col] = '.';
          }
          final first = tigers.first;
          tigers[0] = TigerObstacleConfig(
            tigerId: first.tigerId,
            spawnLocation: target,
            patrolWaypoints: [target, ...first.patrolWaypoints.skip(1)],
            secondsPerTile: first.secondsPerTile,
            chaseSecondsPerTile: first.chaseSecondsPerTile,
            proximityAlertRadius: first.proximityAlertRadius,
            puzzleTimeSpeedMultiplier: 0.0,
          );
        }
        grid[row][col] = 'T';

      case MazeBrushTool.tigerWaypoint:
        if (grid[row][col] == '#' || tigers.isEmpty) return;
        final first = tigers.first;
        final waypoints = List<GridCoord>.of(first.patrolWaypoints);
        if (waypoints.contains(target) && waypoints.length > 2) {
          waypoints.remove(target);
        } else if (!waypoints.contains(target)) {
          waypoints.add(target);
        }
        tigers[0] = TigerObstacleConfig(
          tigerId: first.tigerId,
          spawnLocation: first.spawnLocation,
          patrolWaypoints: waypoints,
          secondsPerTile: first.secondsPerTile,
          chaseSecondsPerTile: first.chaseSecondsPerTile,
          proximityAlertRadius: first.proximityAlertRadius,
          puzzleTimeSpeedMultiplier: 0.0,
        );

      case MazeBrushTool.safeAlcove:
        if (grid[row][col] == '#') grid[row][col] = '.';
        if (safeAlcoves.contains(target)) {
          safeAlcoves.remove(target);
        } else {
          safeAlcoves.add(target);
        }

      case MazeBrushTool.bonusScroll:
        clearTokenIfSpecial(row, col);
        if (grid[bonusCoord.row][bonusCoord.col] == 'D') {
          grid[bonusCoord.row][bonusCoord.col] = '.';
        }
        grid[row][col] = 'D';
        bonusCoord = target;

      case MazeBrushTool.puzzleGate:
        clearTokenIfSpecial(row, col);
        // Remove previous position of `_selectedGateId` if already placed.
        for (var r = 1; r < maze.rows - 1; r++) {
          for (var c = 1; c < maze.cols - 1; c++) {
            if (grid[r][c] == _selectedGateId) grid[r][c] = '.';
          }
        }
        grid[row][col] = _selectedGateId;
        final existingIdx = gates.indexWhere(
          (g) => g.gateId == _selectedGateId,
        );
        if (existingIdx >= 0) {
          final old = gates[existingIdx];
          gates[existingIdx] = KhmerPuzzleGateConfig(
            gateId: old.gateId,
            location: target,
            targetTiles: old.targetTiles,
            formedWord: old.formedWord,
            transliteration: old.transliteration,
            englishMeaning: old.englishMeaning,
            visualCueAsset: old.visualCueAsset,
            distractorTiles: old.distractorTiles,
            tilesToReveal: old.tilesToReveal,
          );
        } else {
          gates.add(
            KhmerPuzzleGateConfig(
              gateId: _selectedGateId,
              location: target,
              targetTiles: const ['ភ្ន', 'ំ'],
              formedWord: 'ភ្នំ',
              transliteration: 'Phnom',
              englishMeaning: 'Mountain',
              visualCueAsset: 'assets/images/vocabulary/mountain.png',
              distractorTiles: const ['ា', 'ោ'],
              tilesToReveal: const [],
            ),
          );
          assignments.add(
            PuzzleAssignment(
              levelId: _current.levelId,
              gateId: _selectedGateId,
              order: assignments.length + 1,
              puzzleType: PuzzleType.shortWordBuilding,
              difficulty: _current.metadata.difficulty,
              category: 'nature',
              targetVocabularyId: 'mountain',
            ),
          );
        }
        gates.sort((a, b) => a.gateId.compareTo(b.gateId));
        assignments = [
          for (final (idx, g) in gates.indexed)
            _assignmentForGate(assignments, g.gateId, idx + 1),
        ];

      case MazeBrushTool.gateLockedTile:
        if (grid[row][col] == '#') grid[row][col] = '.';
        if (target == kidSpawn) return;
        final gIdx = gates.indexWhere((g) => g.gateId == _selectedGateId);
        if (gIdx < 0) return;
        final g = gates[gIdx];
        final reveal = List<GridCoord>.of(g.tilesToReveal);
        if (reveal.contains(target)) {
          reveal.remove(target);
        } else {
          // Ensure no other gate already owns this locked path tile.
          gates = [
            for (final other in gates)
              other.gateId == _selectedGateId
                  ? other
                  : KhmerPuzzleGateConfig(
                      gateId: other.gateId,
                      location: other.location,
                      targetTiles: other.targetTiles,
                      formedWord: other.formedWord,
                      transliteration: other.transliteration,
                      englishMeaning: other.englishMeaning,
                      visualCueAsset: other.visualCueAsset,
                      distractorTiles: other.distractorTiles,
                      tilesToReveal: other.tilesToReveal
                          .where((c) => c != target)
                          .toList(),
                    ),
          ];
          reveal.add(target);
        }
        gates[gIdx] = KhmerPuzzleGateConfig(
          gateId: g.gateId,
          location: g.location,
          targetTiles: g.targetTiles,
          formedWord: g.formedWord,
          transliteration: g.transliteration,
          englishMeaning: g.englishMeaning,
          visualCueAsset: g.visualCueAsset,
          distractorTiles: g.distractorTiles,
          tilesToReveal: reveal,
        );
    }

    final nextMaze = LevelConfig(
      levelNumber: maze.levelNumber,
      levelNameEn: maze.levelNameEn,
      levelNameKm: maze.levelNameKm,
      unlockedByDefault: maze.unlockedByDefault,
      rows: maze.rows,
      cols: maze.cols,
      rawAsciiGrid: grid,
      kidSpawn: kidSpawn,
      elephantGoal: elephantGoal,
      tutorialSafeZone: tutorialSafe,
      safeWaitingAlcoves: safeAlcoves,
      minorBranchRewardCoord: bonusCoord,
      initialHintsAvailable: maze.initialHintsAvailable,
      puzzleGates: gates,
      tigers: tigers,
      onboardingSteps: maze.onboardingSteps,
    );

    _commit(_current.copyWith(maze: nextMaze, gateAssignments: assignments));
  }

  PuzzleAssignment _assignmentForGate(
    List<PuzzleAssignment> current,
    String gateId,
    int order,
  ) {
    for (final a in current) {
      if (a.gateId == gateId) {
        return PuzzleAssignment(
          levelId: _current.levelId,
          gateId: gateId,
          order: order,
          puzzleType: a.puzzleType,
          difficulty: a.difficulty,
          category: a.category,
          targetVocabularyId: a.targetVocabularyId,
        );
      }
    }
    return PuzzleAssignment(
      levelId: _current.levelId,
      gateId: gateId,
      order: order,
      puzzleType: PuzzleType.shortWordBuilding,
      difficulty: _current.metadata.difficulty,
      category: 'nature',
      targetVocabularyId: 'mountain',
    );
  }

  /// A replacement applies to every cell of this role in the current level.
  void setBrushImage(MazeBrushTool tool, BrushImage? image) {
    final images = {..._current.metadata.visual.brushImages};
    if (image == null) {
      images.remove(tool);
    } else {
      images[tool] = image;
    }
    updateLevelSettings(brushImages: Map.unmodifiable(images));
  }

  /// Updates level titles, descriptions, difficulty, lives, scoring, and Tiger speeds.
  void updateLevelSettings({
    String? titleEn,
    String? titleKm,
    String? descriptionEn,
    String? descriptionKm,
    PuzzleDifficulty? difficulty,
    int? initialLives,
    int? basePointsPerGate,
    int? retryPenalty,
    int? perfectBonus,
    String? skin,
    Map<MazeBrushTool, BrushImage>? brushImages,
    String? theme,
    String? hintKm,
    String? hintEn,
    double? tigerSecondsPerTile,
    double? tigerChaseSecondsPerTile,
    String? releaseNotes,
  }) {
    final maze = _current.maze;
    final meta = _current.metadata;
    final score = meta.scoreSettings;
    final vis = meta.visual;

    final updatedTigers = [
      for (final (i, t) in maze.tigers.indexed)
        i == 0
            ? TigerObstacleConfig(
                tigerId: t.tigerId,
                spawnLocation: t.spawnLocation,
                patrolWaypoints: t.patrolWaypoints,
                secondsPerTile: tigerSecondsPerTile ?? t.secondsPerTile,
                chaseSecondsPerTile:
                    tigerChaseSecondsPerTile ?? t.chaseSecondsPerTile,
                proximityAlertRadius: t.proximityAlertRadius,
                puzzleTimeSpeedMultiplier: 0.0,
              )
            : t,
    ];

    final nextMaze = LevelConfig(
      levelNumber: maze.levelNumber,
      levelNameEn: titleEn ?? maze.levelNameEn,
      levelNameKm: titleKm ?? maze.levelNameKm,
      unlockedByDefault: maze.unlockedByDefault,
      rows: maze.rows,
      cols: maze.cols,
      rawAsciiGrid: maze.rawAsciiGrid,
      kidSpawn: maze.kidSpawn,
      elephantGoal: maze.elephantGoal,
      tutorialSafeZone: maze.tutorialSafeZone,
      safeWaitingAlcoves: maze.safeWaitingAlcoves,
      minorBranchRewardCoord: maze.minorBranchRewardCoord,
      initialHintsAvailable: maze.initialHintsAvailable,
      puzzleGates: maze.puzzleGates,
      tigers: updatedTigers,
      onboardingSteps: maze.onboardingSteps,
    );

    final nextMeta = LevelMetadata(
      descriptionKm: descriptionKm ?? meta.descriptionKm,
      descriptionEn: descriptionEn ?? meta.descriptionEn,
      difficulty: difficulty ?? meta.difficulty,
      initialLives: initialLives ?? meta.initialLives,
      scoreSettings: LevelScoreSettings(
        basePointsPerGate: basePointsPerGate ?? score.basePointsPerGate,
        retryPenalty: retryPenalty ?? score.retryPenalty,
        perfectBonus: perfectBonus ?? score.perfectBonus,
      ),
      visual: LevelVisualConfig(
        skin: skin ?? vis.skin,
        theme: theme ?? vis.theme,
        backgroundAsset: vis.backgroundAsset,
        hintKm: hintKm ?? vis.hintKm,
        hintEn: hintEn ?? vis.hintEn,
        tileAssets: vis.tileAssets,
        brushImages: brushImages ?? vis.brushImages,
      ),
      requiredRemoteAssets: meta.requiredRemoteAssets,
    );

    _commit(
      _current.copyWith(
        maze: nextMaze,
        metadata: nextMeta,
        releaseNotes: releaseNotes ?? _current.releaseNotes,
      ),
    );
  }

  /// Updates the Khmer puzzle configuration assigned to [gateId].
  void updateGateAssignment({
    required String gateId,
    PuzzleType? puzzleType,
    PuzzleDifficulty? difficulty,
    String? category,
    String? targetVocabularyId,
  }) {
    final nextAssignments = [
      for (final a in _current.gateAssignments)
        if (a.gateId != gateId)
          a
        else
          PuzzleAssignment(
            levelId: _current.levelId,
            gateId: gateId,
            order: a.order,
            puzzleType: puzzleType ?? a.puzzleType,
            difficulty: difficulty ?? a.difficulty,
            category: category ?? a.category,
            targetVocabularyId:
                (puzzleType ?? a.puzzleType) == PuzzleType.wordMatching
                ? null
                : (targetVocabularyId ?? a.targetVocabularyId ?? 'mountain'),
          ),
    ];
    _commit(_current.copyWith(gateAssignments: nextAssignments));
  }

  /// Adds or updates a custom Khmer vocabulary question inside the package.
  void upsertCustomVocabularyItem(VocabularyItem item) {
    final items = List<VocabularyItem>.of(_current.customVocabulary);
    final index = items.indexWhere((v) => v.id == item.id);
    if (index >= 0) {
      items[index] = item;
    } else {
      items.add(item);
    }
    _commit(_current.copyWith(customVocabulary: items));
  }

  void removeCustomVocabularyItem(String vocabId) {
    final items = _current.customVocabulary
        .where((v) => v.id != vocabId)
        .toList();
    _commit(_current.copyWith(customVocabulary: items));
  }
}
