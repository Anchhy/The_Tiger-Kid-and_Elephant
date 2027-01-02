import 'dart:math';

import '../generators/picture_matching_generator.dart';
import '../generators/short_word_building_generator.dart';
import '../generators/syllable_ordering_generator.dart';
import '../generators/word_matching_generator.dart';
import '../models/puzzle.dart';
import '../models/puzzle_enums.dart';
import '../models/vocabulary_item.dart';
import '../repositories/khmer_puzzle_repository.dart';
import 'puzzle_difficulty_service.dart';

/// Unified puzzle generator facade used by M3 screens and external callers (M5).
class PuzzleGenerator {
  PuzzleGenerator({
    required this.repository,
    PuzzleDifficultyService? difficultyService,
    Random? random,
  }) : _difficultyService =
           difficultyService ?? const PuzzleDifficultyService(),
       _pictureMatchingGenerator = PictureMatchingGenerator(
         difficultyService: difficultyService,
         random: random,
       ),
       _wordMatchingGenerator = WordMatchingGenerator(
         difficultyService: difficultyService,
         random: random,
       ),
       _syllableOrderingGenerator = SyllableOrderingGenerator(
         difficultyService: difficultyService,
         random: random,
       ),
       _shortWordBuildingGenerator = ShortWordBuildingGenerator(
         difficultyService: difficultyService,
         random: random,
       );

  final KhmerPuzzleRepository repository;
  final PuzzleDifficultyService _difficultyService;
  final PictureMatchingGenerator _pictureMatchingGenerator;
  final WordMatchingGenerator _wordMatchingGenerator;
  final SyllableOrderingGenerator _syllableOrderingGenerator;
  final ShortWordBuildingGenerator _shortWordBuildingGenerator;

  /// Generates a [Puzzle] of [type] and [difficulty] from repository data.
  Future<Puzzle> generate({
    required PuzzleType type,
    required PuzzleDifficulty difficulty,
    String? category,
    String? targetVocabularyId,
    Set<String> excludeVocabularyIds = const {},
    bool onlyVerifiedSpelling = false,
    bool onlyVerifiedMeaning = false,
    bool requireVerifiedSyllables = true,
    bool requireImage = true,
    bool useKhmerDefinitions = false,
  }) async {
    final pool = await repository.queryVocabulary(
      VocabularyQuery(
        category: category,
        onlyVerifiedSpelling: onlyVerifiedSpelling,
        onlyVerifiedMeaning: onlyVerifiedMeaning,
        onlyVerifiedSyllables:
            type == PuzzleType.wordMatching && requireVerifiedSyllables,
      ),
    );

    final verifiedRound =
        onlyVerifiedSpelling && onlyVerifiedMeaning && requireVerifiedSyllables;

    return switch (type) {
      PuzzleType.pictureMatching => _pictureMatchingGenerator.generate(
        vocabularyPool: pool,
        difficulty: difficulty,
        targetVocabularyId: targetVocabularyId,
        excludeVocabularyIds: excludeVocabularyIds,
        requireImage: requireImage,
      ),
      PuzzleType.wordMatching => _wordMatchingGenerator.generate(
        targetVocabularyId: targetVocabularyId,
        vocabularyPool: verifiedRound && targetVocabularyId == null
            ? _matchingPool(pool, difficulty, category)
            : pool,
        difficulty: difficulty,
        excludeVocabularyIds: excludeVocabularyIds,
        useKhmerDefinitions: useKhmerDefinitions,
      ),
      PuzzleType.syllableOrdering => _syllableOrderingGenerator.generate(
        vocabularyPool: pool,
        difficulty: difficulty,
        targetVocabularyId: targetVocabularyId,
        excludeVocabularyIds: excludeVocabularyIds,
        requireVerifiedSyllables: requireVerifiedSyllables,
      ),
      PuzzleType.shortWordBuilding => _shortWordBuildingGenerator.generate(
        vocabularyPool: pool,
        difficulty: difficulty,
        targetVocabularyId: targetVocabularyId,
        excludeVocabularyIds: excludeVocabularyIds,
      ),


    };
  }

  // History can wrap and screens may load with a fresh adapter. Reserve the
  // campaign's fixed words before the matching generator applies either fallback.
  List<VocabularyItem> _matchingPool(
    List<VocabularyItem> pool,
    PuzzleDifficulty difficulty,
    String? category,
  ) {
    final assignments = PuzzleDifficultyService.defaultLevelProfiles.values
        .expand(
          (level) =>
              _difficultyService.getAssignedQuestionsForLevel(level.levelId),
        );
    final assigned = assignments.any(
      (gate) =>
          gate.puzzleType == PuzzleType.wordMatching &&
          gate.difficulty == difficulty &&
          gate.category == category,
    );
    if (!assigned) return pool;

    final reserved = assignments
        .map((gate) => gate.targetVocabularyId)
        .whereType<String>()
        .toSet();
    final tiers = _difficultyService
        .getSettings(difficulty)
        .allowedVocabularyTiers;
    return pool
        .where(
          (item) =>
              tiers.contains(item.difficulty) && !reserved.contains(item.id),
        )
        .toList(growable: false);
  }
}
