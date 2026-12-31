import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final repository = KhmerPuzzleRepository();

  setUpAll(() async {
    await repository.getAllVocabulary();
  });

  group('T107 — Non-repeating Khmer puzzle questions', () {
    test(
      'PuzzleIntegrationAdapter avoids repeating targets across all four modes until exhausted and supports history reset',
      () async {
        final adapter = PuzzleIntegrationAdapter(
          repository: repository,
          generator: PuzzleGenerator(
            repository: repository,
            random: Random(107),
          ),
        );

        // Picture Matching (easy animals has 8 items with images)
        final pictureTargets = <String>{};
        for (var i = 0; i < 8; i++) {
          final outcome = await adapter.loadPuzzle(
            const PuzzleRequest(
              levelId: 'level_01',
              puzzleType: PuzzleType.pictureMatching,
              difficulty: PuzzleDifficulty.easy,
              category: 'animals',
            ),
            useKhmerDefinitions: true,
            avoidRepeats: true,
          );
          expect(outcome.isSuccess, isTrue);
          final id = outcome.puzzle!.targetVocabulary.id;
          expect(
            pictureTargets.add(id),
            isTrue,
            reason: 'Repeated picture target "$id" at round $i',
          );
        }
        expect(pictureTargets, hasLength(8));

        // Reset history for Syllable Ordering (nature has 5 verified >=2-syllable entries)
        adapter.resetAskedHistory();
        expect(adapter.askedVocabularyIds, isEmpty);

        final syllableTargets = <String>{};
        for (var i = 0; i < 5; i++) {
          final outcome = await adapter.loadPuzzle(
            const PuzzleRequest(
              levelId: 'level_04',
              puzzleType: PuzzleType.syllableOrdering,
              difficulty: PuzzleDifficulty.medium,
              category: 'nature',
            ),
            useKhmerDefinitions: true,
            avoidRepeats: true,
          );
          expect(outcome.isSuccess, isTrue);
          final id = outcome.puzzle!.targetVocabulary.id;
          expect(
            syllableTargets.add(id),
            isTrue,
            reason: 'Repeated syllable target "$id" at round $i',
          );
        }
        expect(syllableTargets, hasLength(5));

        // Calling one more round after full exhaustion wraps cleanly without crashing.
        final wrapped = await adapter.loadPuzzle(
          const PuzzleRequest(
            levelId: 'level_04',
            puzzleType: PuzzleType.syllableOrdering,
            difficulty: PuzzleDifficulty.medium,
            category: 'nature',
          ),
          avoidRepeats: true,
        );
        expect(wrapped.isSuccess, isTrue);
        expect(
          adapter.askedVocabularyIds,
          contains(wrapped.puzzle!.targetVocabulary.id),
        );

        // Short Word Building (easy + medium in animals/family/daily_life/food/nature)
        adapter.resetAskedHistory();
        final shortWordTargets = <String>{};
        for (var i = 0; i < 6; i++) {
          final outcome = await adapter.loadPuzzle(
            const PuzzleRequest(
              levelId: 'level_02',
              puzzleType: PuzzleType.shortWordBuilding,
              difficulty: PuzzleDifficulty.easy,
            ),
            useKhmerDefinitions: true,
            avoidRepeats: true,
          );
          expect(outcome.isSuccess, isTrue);
          final id = outcome.puzzle!.targetVocabulary.id;
          expect(
            shortWordTargets.add(id),
            isTrue,
            reason: 'Repeated short-word target "$id" at round $i',
          );
        }
        expect(shortWordTargets, hasLength(6));
      },
    );

    test(
      'PictureMatchingGenerator draws unused allowed-tier items before repeating preferred tier',
      () async {
        final pool = await repository.queryVocabulary(
          const VocabularyQuery(category: 'food'),
        );
        // Medium difficulty allows {easy, medium}; food has 5 medium + 5 easy.
        final generator = PictureMatchingGenerator(random: Random(19));
        final seen = <String>{};
        for (var i = 0; i < 10; i++) {
          final puzzle = generator.generate(
            vocabularyPool: pool,
            difficulty: PuzzleDifficulty.medium,
            excludeVocabularyIds: seen,
          );
          expect(
            seen.add(puzzle.targetVocabulary.id),
            isTrue,
            reason:
                'Repeated food word "${puzzle.targetVocabulary.id}" at index $i',
          );
        }
        expect(seen, hasLength(10));
      },
    );

    test(
      'Level 5 draws five verified daily life pairs on entry and retry',
      () async {
        const ids = {'farmer', 'bridge', 'drum', 'key', 'house'};
        final pool = await repository.queryVocabulary(
          const VocabularyQuery(
            category: 'daily_life',
            onlyVerifiedMeaning: true,
            onlyVerifiedSpelling: true,
            onlyVerifiedSyllables: true,
            requireImage: true,
          ),
        );
        final tiers = const PuzzleDifficultyService()
            .getSettingsForLevel('level_05')
            .allowedVocabularyTiers;
        expect(
          pool
              .where(
                (item) =>
                    tiers.contains(item.difficulty) && item.id != 'bicycle',
              )
              .map((item) => item.id),
          unorderedEquals(ids),
        );
        for (var seed = 0; seed < 16; seed++) {
          final adapter = PuzzleIntegrationAdapter(
            repository: repository,
            generator: PuzzleGenerator(
              repository: repository,
              random: Random(seed),
            ),
          );
          // Standalone screen, first tracked load, then a tracked retry.
          for (final trackHistory in [false, true, true]) {
            final outcome = await adapter.loadPuzzleForCheckpoint(
              levelId: 'level_05',
              gateId: 'G2',
              useKhmerDefinitions: seed.isEven,
              avoidRepeats: trackHistory,
            );
            expect(outcome.isSuccess, isTrue, reason: outcome.error?.message);
            final puzzle = outcome.puzzle!;
            expect(
              puzzle.prompt.options.map(
                (option) => puzzle.answerKey.itemsByOptionId[option.id]!.id,
              ),
              unorderedEquals(ids),
              reason: 'seed $seed',
            );
          }
        }
      },
    );

    for (final seed in [0, 4, 121, 123]) {
      test('Levels 1-5 serve 24 distinct verified targets (seed $seed)', () async {
        final adapter = PuzzleIntegrationAdapter(
          repository: repository,
          generator: PuzzleGenerator(
            repository: repository,
            random: Random(seed),
          ),
        );
        final seenAcrossLevels = <String>{};

        // Track every word served across all Level 1..5 curated checkpoints.
        for (final levelId in [
          'level_01',
          'level_02',
          'level_03',
          'level_04',
          'level_05',
        ]) {
          for (final gateId in ['G1', 'G2', 'G3']) {
            final outcome = await adapter.loadPuzzleForCheckpoint(
              levelId: levelId,
              gateId: gateId,
              useKhmerDefinitions: seed.isEven,
              avoidRepeats: true,
            );
            expect(
              outcome.isSuccess,
              isTrue,
              reason: '$levelId $gateId failed: ${outcome.error?.message}',
            );
            final puzzle = outcome.puzzle!;
            if (puzzle.type == PuzzleType.wordMatching) {
              for (final option in puzzle.prompt.options) {
                final item = puzzle.answerKey.itemsByOptionId[option.id]!;
                expect(item.verification.areSyllablesVerified, isTrue);
                expect(
                  seenAcrossLevels.add(item.id),
                  isTrue,
                  reason:
                      'Repeated word "${item.id}" in $levelId $gateId WordMatching',
                );
              }
            } else {
              expect(
                seenAcrossLevels.add(puzzle.targetVocabulary.id),
                isTrue,
                reason:
                    'Repeated target "${puzzle.targetVocabulary.id}" in $levelId $gateId',
              );
            }
          }
        }
        // L1: cow + 3 food pairs + ta = 5
        // L2: monkey + star + forest = 3
        // L3: mountain + flower + rain = 3
        // L4: bicycle + 4 medium food pairs + book = 6
        // L5: school + 5 daily_life pairs + butterfly = 7
        expect(seenAcrossLevels, hasLength(24));
        expect(adapter.askedVocabularyIds, seenAcrossLevels);
      });
    }

    test(
      'GameSessionManager tracks all Word Matching pair IDs across rounds without repeats',
      () async {
        final session = GameSessionManager(
          repository: repository,
          generator: PuzzleGenerator(repository: repository, random: Random(5)),
        );
        await session.startSession(
          const GameConfig(
            questionsPerSession: 3,
            initialLives: 3,
            difficulty: PuzzleDifficulty.easy,
            puzzleType: PuzzleType.wordMatching,
          ),
        );
        session.beginPlaying();

        final matchedVocabIdsAcrossSession = <String>{};
        for (var round = 0; round < 3; round++) {
          final puzzle = session.currentQuestion!;
          for (final entry in puzzle.answerKey.expectedPairs.entries) {
            final item = puzzle.answerKey.itemsByOptionId[entry.key]!;
            expect(
              matchedVocabIdsAcrossSession.add(item.id),
              isTrue,
              reason:
                  'Repeated pair word "${item.id}" in WordMatching session round $round',
            );
            final res = session.submitAnswer(
              leftOptionId: entry.key,
              rightOptionId: entry.value,
            );
            expect(res?.isSolved, isTrue);
          }
          expect(session.status, GameSessionStatus.answerFeedback);
          final hasNext = await session.nextQuestion();
          expect(hasNext, round < 2);
        }

        // 3 rounds * 3 pairs = 9 unique words tracked without repeats!
        expect(matchedVocabIdsAcrossSession, hasLength(9));
        expect(
          session.usedVocabularyIds,
          containsAll(matchedVocabIdsAcrossSession),
        );
        expect(session.status, GameSessionStatus.completed);
      },
    );
  });
}
