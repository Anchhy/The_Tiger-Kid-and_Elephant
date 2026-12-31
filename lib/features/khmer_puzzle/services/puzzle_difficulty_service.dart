import '../integration/puzzle_assignment.dart';
import '../integration/puzzle_request.dart';
import '../models/puzzle_enums.dart';

/// Configurable difficulty rules controlling puzzle complexity and support.
class DifficultySettings {
  const DifficultySettings({
    required this.optionCount,
    required this.matchingPairCount,
    required this.maxAttempts,
    required this.maxHints,
    required this.allowDirectClue,
    required this.allowedVocabularyTiers,
    this.maxSyllables = 2,
    this.preferSingleSyllable = false,
  });

  /// Number of choices in Picture Matching.
  final int optionCount;

  /// Number of pairs in Word Matching.
  final int matchingPairCount;

  /// Maximum incorrect attempts allowed in a puzzle round.
  final int maxAttempts;

  /// Maximum progressive hints available in a puzzle round.
  final int maxHints;

  /// Whether direct descriptive clues may be shown on the first hint.
  final bool allowDirectClue;

  /// Vocabulary difficulty tiers eligible for selection at this level.
  final Set<PuzzleDifficulty> allowedVocabularyTiers;

  /// Preferred maximum Khmer syllable count for short-word focus (`1`–`2`).
  final int maxSyllables;

  /// Whether single-syllable Khmer words should be prioritized first.
  final bool preferSingleSyllable;

  DifficultySettings copyWith({
    int? optionCount,
    int? matchingPairCount,
    int? maxAttempts,
    int? maxHints,
    bool? allowDirectClue,
    Set<PuzzleDifficulty>? allowedVocabularyTiers,
    int? maxSyllables,
    bool? preferSingleSyllable,
  }) {
    return DifficultySettings(
      optionCount: optionCount ?? this.optionCount,
      matchingPairCount: matchingPairCount ?? this.matchingPairCount,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      maxHints: maxHints ?? this.maxHints,
      allowDirectClue: allowDirectClue ?? this.allowDirectClue,
      allowedVocabularyTiers:
          allowedVocabularyTiers ?? this.allowedVocabularyTiers,
      maxSyllables: maxSyllables ?? this.maxSyllables,
      preferSingleSyllable: preferSingleSyllable ?? this.preferSingleSyllable,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'optionCount': optionCount,
      'matchingPairCount': matchingPairCount,
      'maxAttempts': maxAttempts,
      'maxHints': maxHints,
      'allowDirectClue': allowDirectClue,
      'allowedVocabularyTiers': allowedVocabularyTiers
          .map((tier) => tier.name)
          .toList(growable: false),
      'maxSyllables': maxSyllables,
      'preferSingleSyllable': preferSingleSyllable,
    };
  }

  factory DifficultySettings.fromJson(Map<String, dynamic> json) {
    final optionCount = _readInt(json, 'optionCount', min: 2);
    final matchingPairCount = _readInt(json, 'matchingPairCount', min: 2);
    final maxAttempts = _readInt(json, 'maxAttempts', min: 1);
    final maxHints = _readInt(json, 'maxHints', min: 0);

    final rawMaxSyllables = json['maxSyllables'];
    final int maxSyllables;
    if (rawMaxSyllables == null) {
      maxSyllables = 2;
    } else if (rawMaxSyllables is int && rawMaxSyllables >= 1) {
      maxSyllables = rawMaxSyllables;
    } else {
      throw const FormatException('"maxSyllables" must be an integer >= 1.');
    }

    final rawPreferSingle = json['preferSingleSyllable'];
    final bool preferSingleSyllable;
    if (rawPreferSingle == null) {
      preferSingleSyllable = false;
    } else if (rawPreferSingle is bool) {
      preferSingleSyllable = rawPreferSingle;
    } else {
      throw const FormatException('"preferSingleSyllable" must be a boolean.');
    }

    final rawAllowDirectClue = json['allowDirectClue'];
    if (rawAllowDirectClue is! bool) {
      throw const FormatException('"allowDirectClue" must be a boolean.');
    }

    final rawTiers = json['allowedVocabularyTiers'];
    if (rawTiers is! List || rawTiers.isEmpty) {
      throw const FormatException(
        '"allowedVocabularyTiers" must be a non-empty list.',
      );
    }

    final tiers = <PuzzleDifficulty>{};
    for (final item in rawTiers) {
      if (item is! String) {
        throw const FormatException(
          '"allowedVocabularyTiers" entries must be strings.',
        );
      }
      tiers.add(PuzzleDifficulty.fromString(item));
    }

    return DifficultySettings(
      optionCount: optionCount,
      matchingPairCount: matchingPairCount,
      maxAttempts: maxAttempts,
      maxHints: maxHints,
      allowDirectClue: rawAllowDirectClue,
      allowedVocabularyTiers: Set.unmodifiable(tiers),
      maxSyllables: maxSyllables,
      preferSingleSyllable: preferSingleSyllable,
    );
  }

  static int _readInt(
    Map<String, dynamic> json,
    String key, {
    required int min,
  }) {
    final value = json[key];
    if (value is! int || value < min) {
      throw FormatException('"$key" must be an integer >= $min.');
    }
    return value;
  }
}

/// Level-scoped puzzle difficulty profile aligning M1 maze levels with M3 tiers.
class LevelDifficultyProfile {
  const LevelDifficultyProfile({
    required this.levelNumber,
    required this.levelId,
    required this.difficulty,
    required this.recommendedPuzzleTypes,
    this.preferredCategory,
  });

  final int levelNumber;
  final String levelId;
  final PuzzleDifficulty difficulty;
  final List<PuzzleType> recommendedPuzzleTypes;
  final String? preferredCategory;

  Map<String, dynamic> toJson() {
    return {
      'levelNumber': levelNumber,
      'levelId': levelId,
      'difficulty': difficulty.name,
      'recommendedPuzzleTypes': recommendedPuzzleTypes
          .map((type) => type.name)
          .toList(growable: false),
      if (preferredCategory != null && preferredCategory!.isNotEmpty)
        'preferredCategory': preferredCategory,
    };
  }

  factory LevelDifficultyProfile.fromJson(Map<String, dynamic> json) {
    final rawLevelNumber = json['levelNumber'];
    if (rawLevelNumber is! int || rawLevelNumber < 1) {
      throw const FormatException('"levelNumber" must be an integer >= 1.');
    }

    final rawLevelId = json['levelId'];
    if (rawLevelId is! String || rawLevelId.trim().isEmpty) {
      throw const FormatException('"levelId" must be a non-empty string.');
    }

    final rawDifficulty = json['difficulty'];
    if (rawDifficulty is! String || rawDifficulty.trim().isEmpty) {
      throw const FormatException('"difficulty" must be a non-empty string.');
    }

    final rawTypes = json['recommendedPuzzleTypes'];
    if (rawTypes is! List || rawTypes.isEmpty) {
      throw const FormatException(
        '"recommendedPuzzleTypes" must be a non-empty list.',
      );
    }

    final types = <PuzzleType>[];
    for (final rawType in rawTypes) {
      if (rawType is! String || rawType.trim().isEmpty) {
        throw const FormatException(
          '"recommendedPuzzleTypes" entries must be non-empty strings.',
        );
      }
      types.add(_parsePuzzleType(rawType));
    }

    final rawCategory = json['preferredCategory'];
    if (rawCategory != null && rawCategory is! String) {
      throw const FormatException(
        '"preferredCategory" must be a string when provided.',
      );
    }
    final normalizedCategory = (rawCategory as String?)?.trim();

    return LevelDifficultyProfile(
      levelNumber: rawLevelNumber,
      levelId: rawLevelId.trim(),
      difficulty: PuzzleDifficulty.fromString(rawDifficulty),
      recommendedPuzzleTypes: List.unmodifiable(types),
      preferredCategory:
          (normalizedCategory == null || normalizedCategory.isEmpty)
          ? null
          : normalizedCategory,
    );
  }

  static PuzzleType _parsePuzzleType(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'picturematching' || 'picture_matching' => PuzzleType.pictureMatching,
      'wordmatching' || 'word_matching' => PuzzleType.wordMatching,
      'syllableordering' || 'syllable_ordering' => PuzzleType.syllableOrdering,
      'shortwordbuilding' ||
      'short_word_building' ||
      'wordbuilding' ||
      'word_building' => PuzzleType.shortWordBuilding,
      _ => throw FormatException('Unknown puzzleType: $raw'),
    };
  }
}

/// Centralized, configurable difficulty manager for all M3 puzzle modes.
class PuzzleDifficultyService {
  const PuzzleDifficultyService({
    this.customSettings,
    this.customLevelProfiles,
  });

  final Map<PuzzleDifficulty, DifficultySettings>? customSettings;
  final Map<int, LevelDifficultyProfile>? customLevelProfiles;

  static const Map<PuzzleDifficulty, DifficultySettings> defaultSettings = {
    PuzzleDifficulty.easy: DifficultySettings(
      optionCount: 3,
      matchingPairCount: 3,
      maxAttempts: 4,
      maxHints: 3,
      allowDirectClue: true,
      allowedVocabularyTiers: {PuzzleDifficulty.easy},
      maxSyllables: 2,
      preferSingleSyllable: true,
    ),
    PuzzleDifficulty.medium: DifficultySettings(
      optionCount: 4,
      matchingPairCount: 4,
      maxAttempts: 3,
      maxHints: 2,
      allowDirectClue: true,
      allowedVocabularyTiers: {PuzzleDifficulty.easy, PuzzleDifficulty.medium},
      maxSyllables: 2,
      preferSingleSyllable: false,
    ),
    PuzzleDifficulty.hard: DifficultySettings(
      optionCount: 5,
      matchingPairCount: 5,
      maxAttempts: 2,
      maxHints: 1,
      allowDirectClue: false,
      allowedVocabularyTiers: {PuzzleDifficulty.medium, PuzzleDifficulty.hard},
      maxSyllables: 2,
      preferSingleSyllable: false,
    ),
  };

  /// Default progression profiles for maze Levels 1–5 (`level_01`..`level_05`).
  static const Map<int, LevelDifficultyProfile> defaultLevelProfiles = {
    1: LevelDifficultyProfile(
      levelNumber: 1,
      levelId: 'level_01',
      difficulty: PuzzleDifficulty.easy,
      recommendedPuzzleTypes: [
        PuzzleType.pictureMatching,
        PuzzleType.wordMatching,
        PuzzleType.shortWordBuilding,
      ],
      preferredCategory: 'animals',
    ),
    2: LevelDifficultyProfile(
      levelNumber: 2,
      levelId: 'level_02',
      difficulty: PuzzleDifficulty.medium,
      recommendedPuzzleTypes: [
        PuzzleType.wordMatching,
        PuzzleType.pictureMatching,
      ],
      preferredCategory: 'food',
    ),
    3: LevelDifficultyProfile(
      levelNumber: 3,
      levelId: 'level_03',
      difficulty: PuzzleDifficulty.medium,
      recommendedPuzzleTypes: [
        PuzzleType.wordMatching,
        PuzzleType.syllableOrdering,
      ],
      preferredCategory: 'nature',
    ),
    4: LevelDifficultyProfile(
      levelNumber: 4,
      levelId: 'level_04',
      difficulty: PuzzleDifficulty.medium,
      recommendedPuzzleTypes: [
        PuzzleType.syllableOrdering,
        PuzzleType.wordMatching,
        PuzzleType.pictureMatching,
      ],
      preferredCategory: null,
    ),
    5: LevelDifficultyProfile(
      levelNumber: 5,
      levelId: 'level_05',
      difficulty: PuzzleDifficulty.hard,
      recommendedPuzzleTypes: [
        PuzzleType.syllableOrdering,
        PuzzleType.wordMatching,
        PuzzleType.pictureMatching,
      ],
      preferredCategory: null,
    ),
  };

  /// Builds a [PuzzleDifficultyService] from JSON difficulty and level maps.
  factory PuzzleDifficultyService.fromJson(Map<String, dynamic> json) {
    Map<PuzzleDifficulty, DifficultySettings>? parsedSettings;
    final rawDifficulties = json['difficulties'];
    if (rawDifficulties != null) {
      if (rawDifficulties is! Map<String, dynamic>) {
        throw const FormatException('"difficulties" must be a JSON object.');
      }
      parsedSettings = <PuzzleDifficulty, DifficultySettings>{};
      for (final entry in rawDifficulties.entries) {
        final rawValue = entry.value;
        if (rawValue is! Map<String, dynamic>) {
          throw FormatException(
            'Difficulty "${entry.key}" configuration must be a JSON object.',
          );
        }
        parsedSettings[PuzzleDifficulty.fromString(entry.key)] =
            DifficultySettings.fromJson(rawValue);
      }
    }

    Map<int, LevelDifficultyProfile>? parsedLevels;
    final rawLevels = json['levels'];
    if (rawLevels != null) {
      if (rawLevels is! List) {
        throw const FormatException('"levels" must be a JSON list.');
      }
      parsedLevels = <int, LevelDifficultyProfile>{};
      for (final rawProfile in rawLevels) {
        if (rawProfile is! Map<String, dynamic>) {
          throw const FormatException(
            'Each entry in "levels" must be an object.',
          );
        }
        final profile = LevelDifficultyProfile.fromJson(rawProfile);
        parsedLevels[profile.levelNumber] = profile;
      }
    }

    return PuzzleDifficultyService(
      customSettings: parsedSettings == null
          ? null
          : Map.unmodifiable(parsedSettings),
      customLevelProfiles: parsedLevels == null
          ? null
          : Map.unmodifiable(parsedLevels),
    );
  }

  /// Parses the positive level number from a maze [levelId] when present.
  static int? parseLevelNumber(String levelId) {
    final match = RegExp(r'(\d+)').firstMatch(levelId);
    if (match == null) {
      return null;
    }
    final parsed = int.tryParse(match.group(1)!);
    if (parsed == null || parsed <= 0) {
      return null;
    }
    return parsed;
  }

  /// Returns the configured [DifficultySettings] for [difficulty].
  DifficultySettings getSettings(PuzzleDifficulty difficulty) {
    final override = customSettings?[difficulty];
    if (override != null) {
      return override;
    }
    return defaultSettings[difficulty]!;
  }

  /// Resolves the [LevelDifficultyProfile] for [levelNumber], clamping to
  /// configured level bounds (`1`..max configured level).
  LevelDifficultyProfile getProfileForLevelNumber(int levelNumber) {
    final profiles = <int, LevelDifficultyProfile>{
      ...defaultLevelProfiles,
      ...?customLevelProfiles,
    };
    final sortedKeys = profiles.keys.toList()..sort();
    final minLevel = sortedKeys.first;
    final maxLevel = sortedKeys.last;
    final clamped = levelNumber.clamp(minLevel, maxLevel);
    return profiles[clamped] ??
        profiles[sortedKeys.lastWhere(
          (k) => k <= clamped,
          orElse: () => minLevel,
        )]!;
  }

  /// Resolves the [LevelDifficultyProfile] matching [levelId] (`level_01`..`level_05`).
  LevelDifficultyProfile getProfileForLevel(String levelId) {
    final parsed = parseLevelNumber(levelId);
    return getProfileForLevelNumber(parsed ?? 1);
  }

  /// Resolves the [PuzzleDifficulty] assigned to [levelId].
  PuzzleDifficulty resolveDifficultyForLevel(String levelId) {
    return getProfileForLevel(levelId).difficulty;
  }

  /// Returns the [DifficultySettings] applied for [levelId].
  DifficultySettings getSettingsForLevel(String levelId) {
    return getSettings(resolveDifficultyForLevel(levelId));
  }

  static const _assignments = <String, List<PuzzleAssignment>>{
    // Village Trail eases beginners through Picture -> Word -> Short Word.
    // Categories stay disjoint (animals / food / family) so words never repeat.
    'level_01': [
      PuzzleAssignment(
        levelId: 'level_01',
        gateId: 'G1',
        order: 1,
        puzzleType: PuzzleType.pictureMatching,
        difficulty: PuzzleDifficulty.easy,
        category: 'animals',
        targetVocabularyId: 'cow',
      ),
      PuzzleAssignment(
        levelId: 'level_01',
        gateId: 'G2',
        order: 2,
        puzzleType: PuzzleType.wordMatching,
        difficulty: PuzzleDifficulty.easy,
        category: 'food',
      ),
      PuzzleAssignment(
        levelId: 'level_01',
        gateId: 'G3',
        order: 3,
        puzzleType: PuzzleType.shortWordBuilding,
        difficulty: PuzzleDifficulty.easy,
        category: 'family',
        targetVocabularyId: 'ta',
      ),
    ],
    // River Crossing uses these assignments at the three bridge gates.
    'level_02': [
      PuzzleAssignment(
        levelId: 'level_02',
        gateId: 'G1',
        order: 1,
        puzzleType: PuzzleType.shortWordBuilding,
        difficulty: PuzzleDifficulty.medium,
        category: 'animals',
        targetVocabularyId: 'monkey',
      ),
      PuzzleAssignment(
        levelId: 'level_02',
        gateId: 'G2',
        order: 2,
        puzzleType: PuzzleType.shortWordBuilding,
        difficulty: PuzzleDifficulty.medium,
        category: 'nature',
        targetVocabularyId: 'star',
      ),
      PuzzleAssignment(
        levelId: 'level_02',
        gateId: 'G3',
        order: 3,
        puzzleType: PuzzleType.syllableOrdering,
        difficulty: PuzzleDifficulty.medium,
        category: 'nature',
        targetVocabularyId: 'forest',
      ),
    ],
    // Jungle Trail assigns distinct nature words across all three jungle gates.
    'level_03': [
      PuzzleAssignment(
        levelId: 'level_03',
        gateId: 'G1',
        order: 1,
        puzzleType: PuzzleType.shortWordBuilding,
        difficulty: PuzzleDifficulty.medium,
        category: 'nature',
        targetVocabularyId: 'mountain',
      ),
      PuzzleAssignment(
        levelId: 'level_03',
        gateId: 'G2',
        order: 2,
        puzzleType: PuzzleType.shortWordBuilding,
        difficulty: PuzzleDifficulty.medium,
        category: 'nature',
        targetVocabularyId: 'flower',
      ),
      PuzzleAssignment(
        levelId: 'level_03',
        gateId: 'G3',
        order: 3,
        puzzleType: PuzzleType.syllableOrdering,
        difficulty: PuzzleDifficulty.medium,
        category: 'nature',
        targetVocabularyId: 'rain',
      ),
    ],
    // Ancient Temple (Level 4) mixes all three medium puzzle modes with
    // verified vocabulary distinct from Levels 1-3.
    'level_04': [
      PuzzleAssignment(
        levelId: 'level_04',
        gateId: 'G1',
        order: 1,
        puzzleType: PuzzleType.pictureMatching,
        difficulty: PuzzleDifficulty.medium,
        category: 'daily_life',
        targetVocabularyId: 'bicycle',
      ),
      PuzzleAssignment(
        levelId: 'level_04',
        gateId: 'G2',
        order: 2,
        puzzleType: PuzzleType.wordMatching,
        difficulty: PuzzleDifficulty.medium,
        category: 'food',
      ),
      PuzzleAssignment(
        levelId: 'level_04',
        gateId: 'G3',
        order: 3,
        puzzleType: PuzzleType.syllableOrdering,
        difficulty: PuzzleDifficulty.medium,
        category: 'education',
        targetVocabularyId: 'book',
      ),
    ],
    // Elephant Sanctuary (Level 5) escalates to hard-tier multi-syllable
    // challenges across syllable ordering, word matching, and picture matching.
    'level_05': [
      PuzzleAssignment(
        levelId: 'level_05',
        gateId: 'G1',
        order: 1,
        puzzleType: PuzzleType.syllableOrdering,
        difficulty: PuzzleDifficulty.hard,
        category: 'education',
        targetVocabularyId: 'school',
      ),
      PuzzleAssignment(
        levelId: 'level_05',
        gateId: 'G2',
        order: 2,
        puzzleType: PuzzleType.wordMatching,
        difficulty: PuzzleDifficulty.hard,
        category: 'daily_life',
      ),
      PuzzleAssignment(
        levelId: 'level_05',
        gateId: 'G3',
        order: 3,
        puzzleType: PuzzleType.pictureMatching,
        difficulty: PuzzleDifficulty.hard,
        category: 'animals',
        targetVocabularyId: 'butterfly',
      ),
    ],
  };

  /// Curated questions in route order, or an empty list for an unassigned level.
  /// These are independent of the general level profiles and their clamping.
  List<PuzzleAssignment> getAssignedQuestionsForLevel(String levelId) =>
      _assignments[levelId.trim()] ?? const [];

  /// Select by gate ID or, when the maze has no IDs, by one-based route order.
  /// Returns null for unknown levels, missing selectors or ambiguous requests.
  PuzzleRequest? buildRequestForCheckpoint({
    required String levelId,
    String? gateId,
    int? checkpointOrder,
  }) {
    if (gateId != null && checkpointOrder != null) return null;
    final gate = gateId?.trim();
    for (final question in getAssignedQuestionsForLevel(levelId)) {
      if (question.gateId == gate || question.order == checkpointOrder) {
        return question.toRequest();
      }
    }
    return null;
  }

  /// Builds a [PuzzleRequest] calibrated to [levelId]'s configured profile.
  PuzzleRequest buildRequestForLevel({
    required String levelId,
    PuzzleType? puzzleType,
    PuzzleDifficulty? difficultyOverride,
    String? categoryOverride,
    bool includePreferredCategory = true,
    PuzzleRequestConfig configuration = const PuzzleRequestConfig(),
  }) {
    final trimmedLevelId = levelId.trim();
    final profile = getProfileForLevel(trimmedLevelId);
    return PuzzleRequest(
      levelId: trimmedLevelId,
      puzzleType: puzzleType ?? profile.recommendedPuzzleTypes.first,
      difficulty: difficultyOverride ?? profile.difficulty,
      category:
          categoryOverride ??
          (includePreferredCategory ? profile.preferredCategory : null),
      configuration: configuration,
    );
  }
}
