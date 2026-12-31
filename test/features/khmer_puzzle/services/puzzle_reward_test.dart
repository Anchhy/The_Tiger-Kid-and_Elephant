import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const rewards = PuzzleRewardService();
  PuzzleResult result({
    int attempts = 1,
    int hints = 0,
    bool solved = true,
    bool duplicate = false,
  }) => PuzzleResult(
    puzzleId: 'test',
    puzzleType: PuzzleType.pictureMatching,
    difficulty: PuzzleDifficulty.easy,
    vocabularyId: 'tiger',
    isSolved: solved,
    attempts: attempts,
    hintsUsed: hints,
    isDuplicate: duplicate,
  );

  test('first try, one hint, retries, last attempt and score floor', () {
    final perfect = rewards.calculate(result());
    expect(perfect.baseScore, 100);
    expect(perfect.firstTryBonus, 10);
    expect(perfect.totalScore, 110);
    expect(perfect.starsEarned, 3);
    expect(perfect.rewardCoins, 3);
    expect(perfect.rewardBadge, 'Word Master');

    final assisted = rewards.calculate(result(hints: 1));
    expect(assisted.hintPenalty, 10);
    expect(assisted.firstTryBonus, 0);
    expect(assisted.totalScore, 90);
    expect(assisted.starsEarned, 2);
    expect(assisted.rewardBadge, 'Golden Stele');
    expect(rewards.calculate(result(attempts: 2)).starsEarned, 2);
    expect(
      rewards.calculate(result(attempts: 2), maxAttempts: 2).starsEarned,
      1,
    );
    final last = rewards.calculate(
      result(attempts: 4, hints: 3),
      maxAttempts: 4,
    );
    expect(last.attemptPenalty, 60);
    expect(last.hintPenalty, 30);
    expect(last.totalScore, 10);
    expect(last.starsEarned, 1);
    expect(last.rewardBadge, 'Angkor Lotus');
    expect(rewards.calculate(result(attempts: 99, hints: 99)).totalScore, 10);
  });

  test('invalid, duplicate or unsolved rounds cannot earn an award', () {
    for (final input in [
      result(solved: false),
      result(duplicate: true),
      result(attempts: 0),
      result(hints: -1),
    ]) {
      final award = rewards.calculate(
        input,
        currentStreak: 5,
        scoreCalculator: (_) => fail('override called'),
      );
      expect(award.totalScore, 0);
      expect(award.starsEarned, 0);
      expect(award.rewardBadge, isEmpty);
      expect(award.rewardCoins, 0);
      expect(award.bonusHintAwarded, isFalse);
    }
    expect(
      rewards.calculate(result(), scoreCalculator: (_) => -1).totalScore,
      0,
    );
  });

  test(
    'streak milestones match GameScoreManager and repeat deterministically',
    () {
      for (final streak in [1, 2, 3, 4, 5, 6]) {
        final award = rewards.calculate(result(), currentStreak: streak);
        expect(award.streakBonus, {3: 5, 5: 10}[streak] ?? 0);
        expect(award.totalScore, 110 + award.streakBonus);
        expect(award.bonusHintAwarded, streak == 5);
        expect(
          rewards.calculate(result(), currentStreak: streak).toJson(),
          award.toJson(),
        );
      }
      expect(
        rewards.calculate(result(hints: 1), currentStreak: 5).bonusHintAwarded,
        isFalse,
      );
    },
  );

  test(
    'JSON preserves rewards, rejects corrupt data and reads legacy events',
    () {
      for (final solved in [true, false]) {
        final input = result(solved: solved);
        final award = rewards.calculate(input, currentStreak: 5);
        final event = PuzzleCompletionEvent.fromResult(
          levelId: 'level_01',
          result: input,
          isCompleted: true,
          reward: award,
        );
        expect(
          PuzzleReward.fromJson(jsonDecode(jsonEncode(award))).toJson(),
          award.toJson(),
        );
        expect(
          PuzzleCompletionEvent.fromJson(
            jsonDecode(jsonEncode(event)),
          ).toJson(),
          event.toJson(),
        );
        final legacy = event.toJson()
          ..remove('starsEarned')
          ..remove('reward');
        expect(PuzzleCompletionEvent.fromJson(legacy).toJson(), legacy);
        for (final change in [
          {'starsEarned': 4},
          {'totalScore': -1},
          {'rewardCoins': 1.5},
          {'bonusHintAwarded': 'yes'},
        ]) {
          expect(
            () => PuzzleReward.fromJson({...award.toJson(), ...change}),
            throwsFormatException,
          );
        }
        for (final change in [
          {'starsEarned': -1},
          {'score': 321},
          {'reward': 'badge'},
        ]) {
          expect(
            () =>
                PuzzleCompletionEvent.fromJson({...event.toJson(), ...change}),
            throwsFormatException,
          );
        }
      }
    },
  );

  test(
    'adapter keeps custom totals in sync and scores each checkpoint once',
    () async {
      var calls = 0;
      final adapter = PuzzleIntegrationAdapter(
        repository: KhmerPuzzleRepository(),
        scoreCalculator: (_) {
          calls++;
          return 42;
        },
      );
      for (final profile
          in PuzzleDifficultyService.defaultLevelProfiles.values) {
        final level = profile.levelId;
        for (final question
            in adapter.difficultyService.getAssignedQuestionsForLevel(level)) {
          final request = question.toRequest();
          final puzzle = (await adapter.loadPuzzleForCheckpoint(
            levelId: level,
            gateId: question.gateId,
          )).puzzle!;
          late final PuzzleCompletionEvent event;
          switch (question.puzzleType) {
            case PuzzleType.pictureMatching:
              final wrongId = puzzle.prompt.options
                  .firstWhere((o) => o.id != puzzle.answerKey.correctOptionId)
                  .id;
              expect(
                adapter
                    .submitAnswer(
                      request: request,
                      puzzle: puzzle,
                      selectedOptionId: wrongId,
                    )
                    .completionEvent,
                isNull,
              );
              event = adapter
                  .submitAnswer(
                    request: request,
                    puzzle: puzzle,
                    selectedOptionId: puzzle.answerKey.correctOptionId,
                    currentStreak: 5,
                  )
                  .completionEvent!;
              expect(
                adapter
                    .submitAnswer(
                      request: request,
                      puzzle: puzzle,
                      selectedOptionId: puzzle.answerKey.correctOptionId,
                    )
                    .completionEvent,
                isNull,
              );
            case PuzzleType.wordMatching:
              final firstPair = puzzle.answerKey.expectedPairs.entries.first;
              final wrongRight = puzzle.prompt.rightOptions
                  .firstWhere((r) => r.id != firstPair.value)
                  .id;
              expect(
                adapter
                    .submitAnswer(
                      request: request,
                      puzzle: puzzle,
                      leftOptionId: firstPair.key,
                      rightOptionId: wrongRight,
                    )
                    .completionEvent,
                isNull,
              );
              PuzzleSubmissionOutcome? last;
              for (final entry in puzzle.answerKey.expectedPairs.entries) {
                last = adapter.submitAnswer(
                  request: request,
                  puzzle: puzzle,
                  leftOptionId: entry.key,
                  rightOptionId: entry.value,
                  currentStreak: 5,
                );
              }
              event = last!.completionEvent!;
              expect(
                adapter
                    .submitAnswer(
                      request: request,
                      puzzle: puzzle,
                      leftOptionId: firstPair.key,
                      rightOptionId: firstPair.value,
                    )
                    .completionEvent,
                isNull,
              );
            case PuzzleType.shortWordBuilding:
            case PuzzleType.syllableOrdering:
              final tiles = puzzle.answerKey.expectedSyllables;
              PuzzleSubmissionOutcome submit(List<String> selection) =>
                  adapter.submitAnswer(
                    request: request,
                    puzzle: puzzle,
                    selectedSyllables: selection,
                    currentStreak: 5,
                  );
              for (final wrong in [
                <String>[],
                [''],
                [tiles.first],
                [tiles.first, tiles.first],
                tiles.reversed.toList(),
                [...tiles, '?'],
              ]) {
                final invalid = submit(wrong);
                expect(invalid.result!.isSolved, isFalse);
                expect(invalid.completionEvent, isNull);
              }
              event = submit(tiles).completionEvent!;
              expect(submit(tiles).completionEvent, isNull);
          }
          expect(event.starsEarned, 3);
          expect(event.score, 42);
          expect(event.reward!.totalScore, 42);
          expect(event.reward!.bonusHintAwarded, isTrue);
          expect(event.levelId, level);
          expect(event.puzzleType, question.puzzleType);
          expect(event.difficulty, profile.difficulty);
          expect(
            PuzzleCompletionEvent.fromJson(
              jsonDecode(jsonEncode(event)),
            ).toJson(),
            event.toJson(),
          );
        }
      }
      expect(calls, 15);
    },
  );
}
