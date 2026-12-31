import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';

class _StringAssetBundle extends CachingAssetBundle {
  _StringAssetBundle(this._payload);

  final String _payload;

  @override
  Future<ByteData> load(String key) async => ByteData(0);

  @override
  Future<String> loadString(String key, {bool cache = true}) async => _payload;
}

void main() {
  group('T58 — PuzzleDifficultyService configuration & level profiles', () {
    test('scales defaults and supports copyWith and JSON', () {
      const service = PuzzleDifficultyService();

      final easy = service.getSettings(PuzzleDifficulty.easy);
      final medium = service.getSettings(PuzzleDifficulty.medium);
      final hard = service.getSettings(PuzzleDifficulty.hard);

      expect(easy.optionCount, 3);
      expect(medium.optionCount, 4);
      expect(hard.optionCount, 5);

      expect(easy.matchingPairCount, 3);
      expect(medium.matchingPairCount, 4);
      expect(hard.matchingPairCount, 5);

      expect(easy.maxAttempts, 4);
      expect(medium.maxAttempts, 3);
      expect(hard.maxAttempts, 2);

      expect(easy.maxHints, 3);
      expect(medium.maxHints, 2);
      expect(hard.maxHints, 1);

      expect(easy.allowDirectClue, isTrue);
      expect(medium.allowDirectClue, isTrue);
      expect(hard.allowDirectClue, isFalse);

      final copied = medium.copyWith(optionCount: 6, maxHints: 4);
      expect(copied.optionCount, 6);
      expect(copied.maxHints, 4);
      expect(copied.matchingPairCount, medium.matchingPairCount);

      final restored = DifficultySettings.fromJson(copied.toJson());
      expect(restored.optionCount, 6);
      expect(restored.matchingPairCount, 4);
      expect(restored.maxAttempts, 3);
      expect(restored.maxHints, 4);
      expect(restored.allowDirectClue, isTrue);
      expect(restored.allowedVocabularyTiers, {
        PuzzleDifficulty.easy,
        PuzzleDifficulty.medium,
      });

      final easyJson = easy.toJson();
      expect(
        () => DifficultySettings.fromJson({...easyJson, 'optionCount': 1}),
        throwsFormatException,
      );
      expect(
        () => DifficultySettings.fromJson({...easyJson, 'maxAttempts': 0}),
        throwsFormatException,
      );
      expect(
        () => DifficultySettings.fromJson({
          ...easyJson,
          'allowedVocabularyTiers': <String>[],
        }),
        throwsFormatException,
      );
    });

    test('parses level IDs, clamps bounds, and round-trips JSON', () {
      const service = PuzzleDifficultyService();

      expect(PuzzleDifficultyService.parseLevelNumber('level_01'), 1);
      expect(PuzzleDifficultyService.parseLevelNumber('level_02_tonle_sap'), 2);
      expect(PuzzleDifficultyService.parseLevelNumber('level-3'), 3);
      expect(PuzzleDifficultyService.parseLevelNumber('level4'), 4);
      expect(PuzzleDifficultyService.parseLevelNumber('5'), 5);
      expect(
        PuzzleDifficultyService.parseLevelNumber('standalone_puzzle'),
        isNull,
      );
      expect(PuzzleDifficultyService.parseLevelNumber('level_0'), isNull);

      expect(
        service.resolveDifficultyForLevel('level_01'),
        PuzzleDifficulty.easy,
      );
      expect(
        service.resolveDifficultyForLevel('level_02'),
        PuzzleDifficulty.medium,
      );
      expect(
        service.resolveDifficultyForLevel('level_03'),
        PuzzleDifficulty.medium,
      );
      expect(
        service.resolveDifficultyForLevel('level_04'),
        PuzzleDifficulty.medium,
      );
      expect(
        service.resolveDifficultyForLevel('level_05'),
        PuzzleDifficulty.hard,
      );

      expect(service.getProfileForLevelNumber(0).levelNumber, 1);
      expect(service.getProfileForLevelNumber(99).levelNumber, 5);
      expect(service.getSettingsForLevel('level_05').optionCount, 5);

      final level3 = service.getProfileForLevel('level_03');
      final restored = LevelDifficultyProfile.fromJson(level3.toJson());
      expect(restored.levelNumber, 3);
      expect(restored.levelId, 'level_03');
      expect(restored.difficulty, PuzzleDifficulty.medium);
      expect(restored.preferredCategory, 'nature');
      expect(restored.recommendedPuzzleTypes, [
        PuzzleType.wordMatching,
        PuzzleType.syllableOrdering,
      ]);
    });

    test('applies JSON custom overrides to adapter and hints', () async {
      const vocabPath = 'assets/data/khmer_vocabulary.json';
      final vocabJson = File(vocabPath).readAsStringSync();
      final repo = KhmerPuzzleRepository(
        loader: KhmerVocabularyLoader(
          assetBundle: _StringAssetBundle(vocabJson),
        ),
      );

      final customService = PuzzleDifficultyService.fromJson({
        'difficulties': {
          'easy': {
            'optionCount': 2,
            'matchingPairCount': 2,
            'maxAttempts': 5,
            'maxHints': 4,
            'allowDirectClue': true,
            'allowedVocabularyTiers': ['easy'],
          },
        },
        'levels': [
          {
            'levelNumber': 1,
            'levelId': 'level_01',
            'difficulty': 'easy',
            'recommendedPuzzleTypes': ['word_matching'],
            'preferredCategory': 'food',
          },
        ],
      });

      final adapter = PuzzleIntegrationAdapter(
        repository: repo,
        difficultyService: customService,
      );

      final outcome = await adapter.loadPuzzleForLevel(
        levelId: 'level_01',
        configuration: const PuzzleRequestConfig(requireImage: false),
      );
      expect(outcome.isSuccess, isTrue);

      final puzzle = outcome.puzzle!;
      expect(puzzle.type, PuzzleType.wordMatching);
      expect(puzzle.difficulty, PuzzleDifficulty.easy);
      expect(puzzle.prompt.options, hasLength(2));
      expect(puzzle.prompt.maxAttempts, 5);
      expect(puzzle.prompt.maxHints, 4);

      final hintSession = adapter.startHintSession(puzzle);
      expect(adapter.requestHint(hintSession).maxHints, 4);
    });

    test('loads levels 1-5 across all modes on bundled dataset', () async {
      const vocabPath = 'assets/data/khmer_vocabulary.json';
      final vocabJson = File(vocabPath).readAsStringSync();
      final repo = KhmerPuzzleRepository(
        loader: KhmerVocabularyLoader(
          assetBundle: _StringAssetBundle(vocabJson),
        ),
      );

      const difficultyService = PuzzleDifficultyService();
      final adapter = PuzzleIntegrationAdapter(
        repository: repo,
        difficultyService: difficultyService,
      );

      const levelExpectations = {
        'level_01': PuzzleDifficulty.easy,
        'level_02': PuzzleDifficulty.medium,
        'level_03': PuzzleDifficulty.medium,
        'level_04': PuzzleDifficulty.medium,
        'level_05': PuzzleDifficulty.hard,
      };

      for (final entry in levelExpectations.entries) {
        final levelId = entry.key;
        final expectedDifficulty = entry.value;
        final expectedSettings = difficultyService.getSettings(
          expectedDifficulty,
        );
        final profile = difficultyService.getProfileForLevel(levelId);
        expect(profile.levelId, levelId);
        expect(profile.difficulty, expectedDifficulty);
        expect(
          difficultyService.buildRequestForLevel(levelId: levelId).difficulty,
          expectedDifficulty,
        );
        expect(
          difficultyService
              .getAssignedQuestionsForLevel(levelId)
              .map((gate) => gate.difficulty),
          everyElement(expectedDifficulty),
        );

        for (final type in PuzzleType.values) {
          final outcome = await adapter.loadPuzzleForLevel(
            levelId: levelId,
            puzzleType: type,
            configuration: const PuzzleRequestConfig(requireImage: true),
          );

          expect(
            outcome.isSuccess,
            isTrue,
            reason:
                'Expected $levelId ($type / $expectedDifficulty) to load without error, got ${outcome.error?.code}: ${outcome.error?.message}',
          );

          final puzzle = outcome.puzzle!;
          expect(puzzle.difficulty, expectedDifficulty);
          expect(puzzle.prompt.maxAttempts, expectedSettings.maxAttempts);
          expect(puzzle.prompt.maxHints, expectedSettings.maxHints);

          switch (type) {
            case PuzzleType.pictureMatching:
              expect(
                puzzle.prompt.options,
                hasLength(expectedSettings.optionCount),
              );
            case PuzzleType.wordMatching:
              expect(
                puzzle.prompt.options,
                hasLength(expectedSettings.matchingPairCount),
              );
            case PuzzleType.syllableOrdering:
              expect(
                puzzle.prompt.syllableChips.length,
                greaterThanOrEqualTo(2),
              );
            case PuzzleType.shortWordBuilding:
              expect(puzzle.prompt.expectedTileCount, greaterThanOrEqualTo(2));
              expect(
                puzzle.prompt.syllableChips.length,
                greaterThanOrEqualTo(puzzle.prompt.expectedTileCount!),
              );
          }
        }
      }
    });
  });
}
