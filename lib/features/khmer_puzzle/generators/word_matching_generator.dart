import 'dart:math';

import '../models/puzzle.dart';
import '../models/puzzle_enums.dart';
import '../models/vocabulary_item.dart';
import '../services/puzzle_difficulty_service.dart';

/// Generates Word Matching puzzles with English meanings or Khmer definitions.
class WordMatchingGenerator {
  WordMatchingGenerator({
    PuzzleDifficultyService? difficultyService,
    Random? random,
  }) : _difficultyService =
           difficultyService ?? const PuzzleDifficultyService(),
       _random = random ?? Random();

  final PuzzleDifficultyService _difficultyService;
  final Random _random;

  /// Builds a Word Matching [Puzzle] from [vocabularyPool].
  ///
  /// Ensures unique vocabulary IDs, unique Khmer words, and unambiguous
  /// meanings within the generated round.
  Puzzle generate({
    required List<VocabularyItem> vocabularyPool,
    required PuzzleDifficulty difficulty,
    int? pairCountOverride,
    String? targetVocabularyId,
    Set<String> excludeVocabularyIds = const {},
    String? puzzleId,
    bool useKhmerDefinitions = false,
  }) {
    final settings = _difficultyService.getSettings(difficulty);
    final pairCount = pairCountOverride ?? settings.matchingPairCount;
    if (pairCount < 2) {
      throw const PuzzleGenerationException(
        'Word Matching requires at least 2 pairs.',
      );
    }

    String meaningOf(VocabularyItem item) =>
        useKhmerDefinitions ? item.definitionKm : item.englishMeaning;

    final cleanPool = sanitizeVocabularyPool(
      vocabularyPool,
      requireEnglish: !useKhmerDefinitions,
    ).where((item) => meaningOf(item).trim().isNotEmpty).toList();
    final shortPool = cleanPool
        .where((item) => item.syllableCount <= settings.maxSyllables)
        .toList(growable: false);
    final singlePool = settings.preferSingleSyllable
        ? shortPool
              .where((item) => item.isSingleSyllable)
              .toList(growable: false)
        : const <VocabularyItem>[];

    List<VocabularyItem> exactTier(List<VocabularyItem> items) => items
        .where((item) => item.difficulty == difficulty)
        .toList(growable: false);
    List<VocabularyItem> tierOnly(List<VocabularyItem> items) => items
        .where(
          (item) => settings.allowedVocabularyTiers.contains(item.difficulty),
        )
        .toList(growable: false);
    List<VocabularyItem> freshOnly(List<VocabularyItem> items) => items
        .where((item) => !excludeVocabularyIds.contains(item.id))
        .toList(growable: false);

    // The first chosen word identifies the round in the completion event.
    // A curated gate must receive its assigned word after every shuffle.
    final target = cleanPool.where((item) => item.id == targetVocabularyId);
    if (targetVocabularyId != null && target.isEmpty) {
      throw PuzzleGenerationException(
        'Missing matching target $targetVocabularyId.',
      );
    }
    final sourceOrder = <VocabularyItem>[
      ...target,
      ...(List<VocabularyItem>.of(freshOnly(exactTier(singlePool)))
        ..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(exactTier(shortPool)))
        ..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(tierOnly(singlePool)))
        ..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(tierOnly(shortPool)))
        ..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(exactTier(cleanPool)))
        ..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(singlePool))..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(shortPool))..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(tierOnly(cleanPool)))
        ..shuffle(_random)),
      ...(List<VocabularyItem>.of(freshOnly(cleanPool))..shuffle(_random)),
      ...(List<VocabularyItem>.of(exactTier(shortPool))..shuffle(_random)),
      ...(List<VocabularyItem>.of(tierOnly(shortPool))..shuffle(_random)),
      ...(List<VocabularyItem>.of(tierOnly(cleanPool))..shuffle(_random)),
      ...(List<VocabularyItem>.of(cleanPool)..shuffle(_random)),
    ];

    final chosen = <VocabularyItem>[];
    final usedIds = <String>{};
    final usedKhmer = <String>{};
    final usedMeanings = <String>{};

    for (final item in sourceOrder) {
      if (chosen.length >= pairCount) {
        break;
      }
      final meanings = {
        meaningOf(item).trim().toLowerCase(),
        ...item.allAcceptedMeanings.map((m) => m.toLowerCase()),
      };
      if (usedIds.contains(item.id) ||
          usedKhmer.contains(item.khmerWord) ||
          meanings.any(usedMeanings.contains)) {
        continue;
      }
      usedIds.add(item.id);
      usedKhmer.add(item.khmerWord);
      usedMeanings.addAll(meanings);
      chosen.add(item);
    }

    if (chosen.length < pairCount) {
      throw PuzzleGenerationException(
        'Insufficient unambiguous vocabulary for Word Matching: needed $pairCount pairs, found ${chosen.length}.',
      );
    }

    final leftItems = List<VocabularyItem>.of(chosen)..shuffle(_random);
    final rightItems = List<VocabularyItem>.of(chosen)..shuffle(_random);

    final leftOptions = <PuzzleOption>[];
    final rightOptions = <PuzzleOption>[];
    final rightOptionIdByVocabId = <String, String>{};
    final itemsByOptionId = <String, VocabularyItem>{};

    for (var i = 0; i < rightItems.length; i++) {
      final item = rightItems[i];
      final rightId = 'right_$i';
      rightOptions.add(PuzzleOption(id: rightId, label: meaningOf(item)));
      rightOptionIdByVocabId[item.id] = rightId;
      itemsByOptionId[rightId] = item;
    }

    final expectedPairs = <String, String>{};
    for (var i = 0; i < leftItems.length; i++) {
      final item = leftItems[i];
      final leftId = 'left_$i';
      leftOptions.add(PuzzleOption(id: leftId, label: item.khmerWord));
      itemsByOptionId[leftId] = item;
      expectedPairs[leftId] = rightOptionIdByVocabId[item.id]!;
    }

    final resolvedId = puzzleId ?? 'word_${_random.nextInt(0x100000000)}';

    return Puzzle(
      prompt: PuzzlePrompt(
        puzzleId: resolvedId,
        type: PuzzleType.wordMatching,
        difficulty: difficulty,
        instruction: useKhmerDefinitions
            ? 'ផ្គូផ្គងពាក្យនីមួយៗជាមួយនឹងនិយមន័យរបស់វា។'
            : 'Match each Khmer word with its English meaning.',
        options: List<PuzzleOption>.unmodifiable(leftOptions),
        rightOptions: List<PuzzleOption>.unmodifiable(rightOptions),
        maxAttempts: settings.maxAttempts,
        maxHints: settings.maxHints,
      ),
      targetVocabulary: chosen.first,
      answerKey: PuzzleAnswerKey(
        targetVocabularyId: chosen.first.id,
        expectedPairs: Map<String, String>.unmodifiable(expectedPairs),
        itemsByOptionId: Map<String, VocabularyItem>.unmodifiable(
          itemsByOptionId,
        ),
      ),
    );
  }
}
