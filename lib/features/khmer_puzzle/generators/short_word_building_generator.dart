import 'dart:math';

import '../models/puzzle.dart';
import '../models/puzzle_enums.dart';
import '../models/vocabulary_item.dart';
import '../services/puzzle_difficulty_service.dart';
import '../utils/khmer_text_utils.dart';

/// Generates short Khmer word-building puzzles (`ក + ោ -> កោ` style) using
/// curated consonant/vowel/subscript tiles without splitting Unicode naively.
class ShortWordBuildingGenerator {
  ShortWordBuildingGenerator({
    PuzzleDifficultyService? difficultyService,
    Random? random,
  }) : _difficultyService =
           difficultyService ?? const PuzzleDifficultyService(),
       _random = random ?? Random();

  static const List<String> _fallbackVowelDistractors = [
    'ា',
    'ិ',
    'ី',
    'ុ',
    'ូ',
    'េ',
    'ែ',
    'ោ',
    'ៃ',
  ];

  final PuzzleDifficultyService _difficultyService;
  final Random _random;

  /// Builds a short Khmer word-building [Puzzle] from [vocabularyPool].
  Puzzle generate({
    required List<VocabularyItem> vocabularyPool,
    required PuzzleDifficulty difficulty,
    String? targetVocabularyId,
    Set<String> excludeVocabularyIds = const {},
    String? puzzleId,
  }) {
    final settings = _difficultyService.getSettings(difficulty);
    final cleanPool = sanitizeVocabularyPool(vocabularyPool);

    final VocabularyItem target;
    if (targetVocabularyId != null) {
      final found = cleanPool.where((item) => item.id == targetVocabularyId);
      if (found.isEmpty) {
        throw PuzzleGenerationException(
          'Target vocabulary "$targetVocabularyId" was not found.',
        );
      }
      target = found.first;
      if (!target.supportsShortWordBuilding) {
        throw PuzzleGenerationException(
          'Vocabulary "${target.id}" does not define valid short-word formation tiles.',
        );
      }
    } else {
      final eligible = cleanPool
          .where((item) => item.supportsShortWordBuilding)
          .toList(growable: false);
      if (eligible.isEmpty) {
        throw const PuzzleGenerationException(
          'No vocabulary entries with valid short-word formation tiles were found.',
        );
      }

      final tierMatch = eligible
          .where(
            (item) => settings.allowedVocabularyTiers.contains(item.difficulty),
          )
          .toList(growable: false);
      final preferredMatch = tierMatch
          .where((item) => item.difficulty == difficulty)
          .toList(growable: false);
      final nonExcludedPreferred = preferredMatch
          .where((item) => !excludeVocabularyIds.contains(item.id))
          .toList(growable: false);
      final nonExcludedTier = tierMatch
          .where((item) => !excludeVocabularyIds.contains(item.id))
          .toList(growable: false);
      final nonExcludedAll = eligible
          .where((item) => !excludeVocabularyIds.contains(item.id))
          .toList(growable: false);
      final activeTier = nonExcludedPreferred.isNotEmpty
          ? nonExcludedPreferred
          : (nonExcludedTier.isNotEmpty
                ? nonExcludedTier
                : (nonExcludedAll.isNotEmpty
                      ? nonExcludedAll
                      : (preferredMatch.isNotEmpty
                            ? preferredMatch
                            : (tierMatch.isNotEmpty ? tierMatch : eligible))));
      final shortCapMatch = activeTier
          .where((item) => item.syllableCount <= settings.maxSyllables)
          .toList(growable: false);
      final lengthBase = shortCapMatch.isNotEmpty ? shortCapMatch : activeTier;
      final singleMatch = settings.preferSingleSyllable
          ? lengthBase
                .where((item) => item.isSingleSyllable)
                .toList(growable: false)
          : const <VocabularyItem>[];
      final selectionPool = singleMatch.isNotEmpty ? singleMatch : lengthBase;
      target = selectionPool[_random.nextInt(selectionPool.length)];
    }

    final distractorLimit = switch (difficulty) {
      PuzzleDifficulty.easy => 2,
      PuzzleDifficulty.medium => 3,
      PuzzleDifficulty.hard => 4,
    };

    final tiles = List<String>.of(target.formationTiles);
    final distractors = _pickDistractors(
      curated: target.distractorTiles,
      targetTiles: tiles,
      count: distractorLimit,
    );
    final allChips = _shuffleDistinctPrefix(<String>[
      ...tiles,
      ...distractors,
    ], targetPrefix: tiles);
    // The puzzle ID is public, so keep the target ID in the answer key.
    final resolvedId = puzzleId ?? 'short_${_random.nextInt(0x100000000)}';

    return Puzzle(
      prompt: PuzzlePrompt(
        puzzleId: resolvedId,
        type: PuzzleType.shortWordBuilding,
        difficulty: difficulty,
        instruction:
            'Pair the Khmer consonant and vowel tiles to build the short word.',
        promptText: target.englishMeaning,
        promptImagePath: target.imagePath,
        syllableChips: List<String>.unmodifiable(allChips),
        expectedTileCount: tiles.length,
        maxAttempts: settings.maxAttempts,
        maxHints: settings.maxHints,
      ),
      targetVocabulary: target,
      answerKey: PuzzleAnswerKey(
        targetVocabularyId: target.id,
        expectedSyllables: List<String>.unmodifiable(tiles),
        expectedKhmerWord: target.khmerWord,
      ),
    );
  }

  /// Creates a Level 1 gate puzzle directly from curated gate tile arrays
  /// (e.g. `targetTiles: ['ត', 'ា']`, `formedWord: 'តា'`).
  static Puzzle fromGateTiles({
    required String puzzleId,
    required String formedWord,
    required List<String> targetTiles,
    required List<String> distractorTiles,
    required String englishMeaning,
    String imagePath = '',
    PuzzleDifficulty difficulty = PuzzleDifficulty.easy,
    PuzzleDifficultyService difficultyService = const PuzzleDifficultyService(),
    Random? random,
  }) {
    if (!KhmerTextUtils.hasValidFormationTiles(formedWord, targetTiles)) {
      throw PuzzleGenerationException(
        'Gate word "$formedWord" has invalid formation tiles $targetTiles.',
      );
    }

    final rng = random ?? Random();
    final settings = difficultyService.getSettings(difficulty);
    final cleanDistractors = <String>[];
    for (final d in distractorTiles) {
      if (d.isNotEmpty &&
          !targetTiles.contains(d) &&
          !cleanDistractors.contains(d)) {
        cleanDistractors.add(d);
      }
    }
    final targetItem = VocabularyItem(
      id: puzzleId,
      khmerWord: formedWord,
      syllables: [formedWord],
      formationTiles: List<String>.unmodifiable(targetTiles),
      distractorTiles: List<String>.unmodifiable(cleanDistractors),
      englishMeaning: englishMeaning,
      difficulty: difficulty,
      imagePath: imagePath,
      verification: const VocabularyVerification(
        spelling: VerificationStatus.verified,
        meaning: VerificationStatus.verified,
        syllables: VerificationStatus.verified,
      ),
    );

    final chips = ShortWordBuildingGenerator(random: rng)
        ._shuffleDistinctPrefix([
          ...targetTiles,
          ...cleanDistractors,
        ], targetPrefix: targetTiles);

    return Puzzle(
      prompt: PuzzlePrompt(
        puzzleId: puzzleId,
        type: PuzzleType.shortWordBuilding,
        difficulty: difficulty,
        instruction:
            'Pair the Khmer consonant and vowel tiles to build the short word.',
        promptText: englishMeaning,
        promptImagePath: imagePath,
        syllableChips: List<String>.unmodifiable(chips),
        expectedTileCount: targetTiles.length,
        maxAttempts: settings.maxAttempts,
        maxHints: settings.maxHints,
      ),
      targetVocabulary: targetItem,
      answerKey: PuzzleAnswerKey(
        targetVocabularyId: puzzleId,
        expectedSyllables: List<String>.unmodifiable(targetTiles),
        expectedKhmerWord: formedWord,
      ),
    );
  }

  List<String> _pickDistractors({
    required List<String> curated,
    required List<String> targetTiles,
    required int count,
  }) {
    final result = <String>[];
    final excluded = targetTiles.toSet();
    for (final candidate in curated) {
      if (result.length >= count) {
        break;
      }
      if (candidate.isNotEmpty &&
          !excluded.contains(candidate) &&
          !result.contains(candidate)) {
        result.add(candidate);
      }
    }
    if (result.length < count && curated.isEmpty) {
      final fallback = List<String>.of(_fallbackVowelDistractors)
        ..shuffle(_random);
      for (final candidate in fallback) {
        if (result.length >= count) {
          break;
        }
        if (!excluded.contains(candidate) && !result.contains(candidate)) {
          result.add(candidate);
        }
      }
    }
    return result;
  }

  List<String> _shuffleDistinctPrefix(
    List<String> items, {
    required List<String> targetPrefix,
  }) {
    final copy = List<String>.of(items);
    if (items.toSet().length <= 1) {
      return copy;
    }
    for (var attempt = 0; attempt < 10; attempt++) {
      copy.shuffle(_random);
      if (!_startsWithPrefix(copy, targetPrefix)) {
        return copy;
      }
    }
    if (_startsWithPrefix(copy, targetPrefix) && copy.length >= 2) {
      final last = copy.removeLast();
      copy.insert(0, last);
    }
    return copy;
  }

  bool _startsWithPrefix(List<String> list, List<String> prefix) {
    if (list.length < prefix.length) {
      return false;
    }
    for (var i = 0; i < prefix.length; i++) {
      if (list[i] != prefix[i]) {
        return false;
      }
    }
    return true;
  }
}
