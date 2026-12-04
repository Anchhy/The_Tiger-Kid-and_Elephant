import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';

class _InMemoryVocabBundle extends CachingAssetBundle {
  _InMemoryVocabBundle(this._payload);

  final String _payload;

  @override
  Future<ByteData> load(String key) async => ByteData(0);

  @override
  Future<String> loadString(String key, {bool cache = true}) async => _payload;
}

void main() {
  const pairMeanings = <String, String>{
    'ទឹក': 'Water',
    'ផ្កា': 'Flower',
    'ព្រៃឈើ': 'Forest',
    'ភ្នំ': 'Mountain',
    'បាយ': 'Cooked Rice',
    'នំខេក': 'Cake',
  };

  final sampleJson = jsonEncode([
    {
      'id': 'tiger',
      'khmer': 'ខ្លា',
      'verified_syllables': ['ខ្លា'],
      'english': 'Tiger',
      'category': 'animals',
      'difficulty': 'easy',
      'image': 'assets/images/vocabulary/tiger.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'elephant',
      'khmer': 'ដំរី',
      'verified_syllables': ['ដំ', 'រី'],
      'english': 'Elephant',
      'category': 'animals',
      'difficulty': 'easy',
      'image': 'assets/images/vocabulary/elephant.png',
      'educationalNote': 'ដំរី (damrei) means elephant.',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'cat',
      'khmer': 'ឆ្មា',
      'verified_syllables': ['ឆ្មា'],
      'english': 'Cat',
      'category': 'animals',
      'difficulty': 'easy',
      'image': 'assets/images/vocabulary/cat.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'dog',
      'khmer': 'ឆ្កែ',
      'verified_syllables': ['ឆ្កែ'],
      'english': 'Dog',
      'category': 'animals',
      'difficulty': 'medium',
      'image': 'assets/images/vocabulary/dog.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'duck',
      'khmer': 'ទា',
      'verified_syllables': ['ទា'],
      'english': 'Duck',
      'category': 'animals',
      'difficulty': 'medium',
      'image': 'assets/images/vocabulary/duck.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'fish',
      'khmer': 'ត្រី',
      'verified_syllables': ['ត្រី'],
      'english': 'Fish',
      'category': 'animals',
      'difficulty': 'hard',
      'image': 'assets/images/vocabulary/fish.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'butterfly',
      'khmer': 'មេអំបៅ',
      'verified_syllables': ['មេ', 'អំ', 'បៅ'],
      'english': 'Butterfly',
      'category': 'animals',
      'difficulty': 'hard',
      'image': 'assets/images/vocabulary/butterfly.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'monkey',
      'khmer': 'ស្វា',
      'verified_syllables': ['ស្វា'],
      'english': 'Monkey',
      'category': 'animals',
      'difficulty': 'hard',
      'image': 'assets/images/vocabulary/monkey.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'water',
      'khmer': 'ទឹក',
      'verified_syllables': ['ទឹក'],
      'english': 'Water',
      'category': 'nature',
      'difficulty': 'medium',
      'image': 'assets/images/vocabulary/water.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'flower',
      'khmer': 'ផ្កា',
      'verified_syllables': ['ផ្កា'],
      'english': 'Flower',
      'category': 'nature',
      'difficulty': 'medium',
      'image': 'assets/images/vocabulary/flower.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'forest',
      'khmer': 'ព្រៃឈើ',
      'verified_syllables': ['ព្រៃ', 'ឈើ'],
      'english': 'Forest',
      'category': 'nature',
      'difficulty': 'medium',
      'image': 'assets/images/vocabulary/forest.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'mountain',
      'khmer': 'ភ្នំ',
      'verified_syllables': ['ភ្នំ'],
      'english': 'Mountain',
      'category': 'nature',
      'difficulty': 'medium',
      'image': 'assets/images/vocabulary/mountain.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'rice',
      'khmer': 'បាយ',
      'verified_syllables': ['បាយ'],
      'english': 'Cooked Rice',
      'category': 'food',
      'difficulty': 'easy',
      'image': 'assets/images/vocabulary/rice.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'cake',
      'khmer': 'នំខេក',
      'verified_syllables': ['នំ', 'ខេក'],
      'english': 'Cake',
      'category': 'food',
      'difficulty': 'easy',
      'image': 'assets/images/vocabulary/cake.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
    {
      'id': 'school',
      'khmer': 'សាលារៀន',
      'verified_syllables': ['សា', 'លា', 'រៀន'],
      'english': 'School',
      'category': 'education',
      'difficulty': 'hard',
      'image': 'assets/images/vocabulary/school.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
        'example': 'needs_review',
      },
    },
  ]);

  KhmerPuzzleRepository createRepository() {
    return KhmerPuzzleRepository(
      loader: KhmerVocabularyLoader(
        assetBundle: _InMemoryVocabBundle(sampleJson),
      ),
    );
  }

  PuzzleIntegrationAdapter createDeterministicAdapter(
    KhmerPuzzleRepository repo, {
    PuzzleScoreCalculator? scoreCalculator,
  }) {
    return PuzzleIntegrationAdapter(
      repository: repo,
      generator: PuzzleGenerator(repository: repo, random: Random(7)),
      scoreCalculator:
          scoreCalculator ??
          (result) => (100 - (result.attempts - 1) * 20 - result.hintsUsed * 10)
              .clamp(10, 100),
    );
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  group('T59 — PuzzleCompletionEvent & PuzzleResult verification', () {
    test(
      'PuzzleCompletionEvent fromResult, getters, and JSON round-trip preserve Khmer Unicode',
      () {
        const solvedResult = PuzzleResult(
          puzzleId: 'syl_elephant_1',
          puzzleType: PuzzleType.syllableOrdering,
          difficulty: PuzzleDifficulty.medium,
          vocabularyId: 'elephant',
          isSolved: true,
          attempts: 1,
          hintsUsed: 1,
          feedbackMessage: 'ល្អណាស់! Correct word: ដំរី',
          educationalNote: 'ដំរី (damrei) means elephant.',
        );

        final passedEvent = PuzzleCompletionEvent.fromResult(
          levelId: 'level_03',
          result: solvedResult,
          isCompleted: true,
          score: 90,
        );

        expect(passedEvent.isPassed, isTrue);
        expect(passedEvent.isFailed, isFalse);

        final serialized = passedEvent.toJson();
        final restored = PuzzleCompletionEvent.fromJson(serialized);
        expect(restored.levelId, 'level_03');
        expect(restored.puzzleId, 'syl_elephant_1');
        expect(restored.puzzleType, PuzzleType.syllableOrdering);
        expect(restored.difficulty, PuzzleDifficulty.medium);
        expect(restored.vocabularyId, 'elephant');
        expect(restored.isCompleted, isTrue);
        expect(restored.isCorrect, isTrue);
        expect(restored.isPassed, isTrue);
        expect(restored.isFailed, isFalse);
        expect(restored.attempts, 1);
        expect(restored.hintsUsed, 1);
        expect(restored.score, 90);
        expect(restored.feedbackMessage, contains('ដំរី'));
        expect(restored.educationalNote, contains('ដំរី'));

        const failedResult = PuzzleResult(
          puzzleId: 'pic_tiger_1',
          puzzleType: PuzzleType.pictureMatching,
          difficulty: PuzzleDifficulty.hard,
          vocabularyId: 'tiger',
          isSolved: false,
          attempts: 2,
          hintsUsed: 0,
          feedbackMessage: 'Out of attempts.',
          validationStatus: AnswerValidationStatus.incorrect,
        );
        final failedEvent = PuzzleCompletionEvent.fromResult(
          levelId: 'level_05',
          result: failedResult,
          isCompleted: true,
          score: null,
        );
        expect(failedEvent.isPassed, isFalse);
        expect(failedEvent.isFailed, isTrue);

        final restoredFailed = PuzzleCompletionEvent.fromJson({
          ...failedEvent.toJson(),
          'puzzleType': 'picture_matching',
        });
        expect(restoredFailed.puzzleType, PuzzleType.pictureMatching);
        expect(restoredFailed.score, isNull);
        expect(restoredFailed.isFailed, isTrue);

        expect(
          () => PuzzleCompletionEvent.fromJson({'levelId': ''}),
          throwsFormatException,
        );

        const invalidResult = PuzzleResult(
          puzzleType: PuzzleType.wordMatching,
          difficulty: PuzzleDifficulty.easy,
          vocabularyId: 'water',
          isSolved: false,
          validationStatus: AnswerValidationStatus.invalidInput,
        );
        expect(
          invalidResult.validationStatus,
          AnswerValidationStatus.invalidInput,
        );
      },
    );

    test(
      'Adapter completion events behave deterministically across all modes, difficulties, and duplicates',
      () async {
        final repo = createRepository();
        final adapter = createDeterministicAdapter(repo);

        // 1. Picture Matching across Easy/Medium/Hard maxAttempts exhaustion vs solve.
        for (final difficulty in PuzzleDifficulty.values) {
          const requestType = PuzzleType.pictureMatching;
          final request = PuzzleRequest(
            levelId: 'level_${difficulty.name}',
            puzzleType: requestType,
            difficulty: difficulty,
          );
          final load = await adapter.loadPuzzle(request);
          expect(load.isSuccess, isTrue);
          final puzzle = load.puzzle!;
          final wrongId = puzzle.prompt.options
              .firstWhere((o) => o.id != puzzle.answerKey.correctOptionId)
              .id;

          for (
            var attempt = 1;
            attempt < puzzle.prompt.maxAttempts;
            attempt++
          ) {
            final mid = adapter.submitAnswer(
              request: request,
              puzzle: puzzle,
              selectedOptionId: wrongId,
              attempts: attempt,
            );
            expect(mid.result?.isSolved, isFalse);
            expect(mid.completionEvent, isNull);
          }

          final failOutcome = adapter.submitAnswer(
            request: request,
            puzzle: puzzle,
            selectedOptionId: wrongId,
            attempts: puzzle.prompt.maxAttempts,
          );
          expect(failOutcome.completionEvent?.isFailed, isTrue);
          expect(failOutcome.completionEvent?.score, isNull);

          final passOutcome = adapter.submitAnswer(
            request: request,
            puzzle: puzzle,
            selectedOptionId: puzzle.answerKey.correctOptionId,
            attempts: 1,
          );
          expect(passOutcome.completionEvent?.isPassed, isTrue);
          expect(passOutcome.completionEvent?.score, 100);

          final duplicateOutcome = adapter.submitAnswer(
            request: request,
            puzzle: puzzle,
            selectedOptionId: puzzle.answerKey.correctOptionId,
            alreadyCompleted: true,
          );
          expect(duplicateOutcome.result?.isDuplicate, isTrue);
          expect(duplicateOutcome.completionEvent, isNull);
        }

        // 2. Syllable Ordering preserves exact syllable reconstruction and UNKNOWN_PUZZLE_ID guard.
        const sylRequest = PuzzleRequest(
          levelId: 'level_05',
          puzzleType: PuzzleType.syllableOrdering,
          difficulty: PuzzleDifficulty.hard,
          category: 'education',
          configuration: PuzzleRequestConfig(targetVocabularyId: 'school'),
        );
        final sylLoad = await adapter.loadPuzzle(sylRequest);
        expect(sylLoad.isSuccess, isTrue);
        final sylPuzzle = sylLoad.puzzle!;

        final wrongSyl = adapter.submitAnswer(
          request: sylRequest,
          puzzle: sylPuzzle,
          selectedSyllables: const ['រៀន', 'លា', 'សា'],
          attempts: 1,
        );
        expect(wrongSyl.result?.isSolved, isFalse);
        expect(wrongSyl.completionEvent, isNull);

        final rightSyl = adapter.submitAnswer(
          request: sylRequest,
          puzzle: sylPuzzle,
          selectedSyllables: const ['សា', 'លា', 'រៀន'],
          attempts: 2,
          hintsUsed: 1,
        );
        expect(rightSyl.completionEvent?.isPassed, isTrue);
        expect(rightSyl.completionEvent?.score, 70);

        final unknownIdPuzzle = Puzzle(
          targetVocabulary: sylPuzzle.targetVocabulary,
          prompt: PuzzlePrompt(
            puzzleId: '   ',
            type: PuzzleType.pictureMatching,
            difficulty: PuzzleDifficulty.easy,
            instruction: sylPuzzle.prompt.instruction,
          ),
          answerKey: sylPuzzle.answerKey,
        );
        final unknownIdOutcome = adapter.submitAnswer(
          request: sylRequest,
          puzzle: unknownIdPuzzle,
          selectedSyllables: const ['សា', 'លា', 'រៀន'],
        );
        expect(unknownIdOutcome.isSuccess, isFalse);
        expect(unknownIdOutcome.error?.code, 'UNKNOWN_PUZZLE_ID');
        expect(unknownIdOutcome.completionEvent, isNull);
      },
    );

    testWidgets(
      'KhmerPuzzleScreen.showAsDialog returns null when closed before completing and emits completion event at most once',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(1024, 600));

        final repo = createRepository();
        final adapter = createDeterministicAdapter(repo);
        PuzzleCompletionEvent? canceledDialogResult =
            const PuzzleCompletionEvent(
              levelId: 'placeholder',
              puzzleId: 'placeholder',
              puzzleType: PuzzleType.pictureMatching,
              difficulty: PuzzleDifficulty.easy,
              vocabularyId: 'tiger',
              isCompleted: false,
              isCorrect: false,
              attempts: 0,
              hintsUsed: 0,
            );

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      canceledDialogResult =
                          await KhmerPuzzleScreen.showAsDialog(
                            context,
                            request: const PuzzleRequest(
                              levelId: 'level_01',
                              puzzleType: PuzzleType.pictureMatching,
                              difficulty: PuzzleDifficulty.easy,
                              category: 'animals',
                              configuration: PuzzleRequestConfig(
                                targetVocabularyId: 'tiger',
                              ),
                            ),
                            repository: repo,
                            adapter: adapter,
                          );
                    },
                    child: const Text('Launch Dialog'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Launch Dialog'));
        await tester.pumpAndSettle();

        final closeButton = find.byTooltip('Close');
        await tester.ensureVisible(closeButton);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();

        expect(canceledDialogResult, isNull);

        // Now verify single completion event emission on KhmerPuzzleScreen.fromRequest.
        final completedResults = <PuzzleResult>[];
        final completionEvents = <PuzzleCompletionEvent>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: AngkorPuzzleTheme.storybookThemeData(),
            home: KhmerPuzzleScreen.fromRequest(
              request: const PuzzleRequest(
                levelId: 'level_01',
                puzzleType: PuzzleType.pictureMatching,
                difficulty: PuzzleDifficulty.easy,
                category: 'animals',
                configuration: PuzzleRequestConfig(targetVocabularyId: 'tiger'),
              ),
              repository: repo,
              adapter: adapter,
              onCompleted: completedResults.add,
              onCompletionEvent: completionEvents.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tapText(tester, 'ខ្លា');
        await tapText(tester, 'Submit Answer');
        await tapText(tester, 'Submit Answer');

        expect(completedResults, hasLength(1));
        expect(completionEvents, hasLength(1));
        expect(completionEvents.single.isPassed, isTrue);
      },
    );

    testWidgets(
      'WordMatchingScreen.showAsOverlay with level_03 medium profile emits 4-pair PuzzleCompletionEvent',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(1024, 600));

        final repo = createRepository();
        final adapter = createDeterministicAdapter(repo);
        final request = const PuzzleDifficultyService().buildRequestForLevel(
          levelId: 'level_03',
          puzzleType: PuzzleType.wordMatching,
        );

        PuzzleCompletionEvent? returnedEvent;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      returnedEvent = await WordMatchingScreen.showAsOverlay(
                        context,
                        request: request,
                        repository: repo,
                        adapter: adapter,
                      );
                    },
                    child: const Text('Open Level 3 Word Overlay'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Level 3 Word Overlay'));
        await tester.pumpAndSettle();

        final widget = tester.widget<WordMatchingWidget>(
          find.byType(WordMatchingWidget),
        );
        expect(widget.puzzle!.prompt.options, hasLength(4));

        for (final option in widget.puzzle!.prompt.options) {
          await tapText(tester, option.label);
          await tapText(tester, pairMeanings[option.label]!);
        }

        final closeButton = find.byTooltip('Close');
        await tester.ensureVisible(closeButton);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();

        expect(returnedEvent, isNotNull);
        expect(returnedEvent!.levelId, 'level_03');
        expect(returnedEvent!.difficulty, PuzzleDifficulty.medium);
        expect(returnedEvent!.isPassed, isTrue);
        expect(returnedEvent!.score, 100);
      },
    );

    test(
      'GameSessionManager produces completed and gameOver GameResult summaries with JSON persistence',
      () async {
        final repo = createRepository();

        // Completed multi-question session.
        final completedManager = GameSessionManager(
          repository: repo,
          generator: PuzzleGenerator(repository: repo, random: Random(7)),
        );
        await completedManager.startSession(
          const GameConfig(
            questionsPerSession: 2,
            initialLives: 3,
            difficulty: PuzzleDifficulty.easy,
            puzzleType: PuzzleType.pictureMatching,
            category: 'animals',
            requireImage: false,
          ),
        );
        completedManager.beginPlaying();

        for (var i = 0; i < 2; i++) {
          final q = completedManager.currentQuestion!;
          completedManager.submitAnswer(
            selectedOptionId: q.answerKey.correctOptionId,
          );
          await completedManager.nextQuestion();
        }

        expect(completedManager.status, GameSessionStatus.completed);
        final completedSummary = completedManager.buildResult();
        expect(completedSummary.correctAnswers, 2);
        expect(completedSummary.incorrectAnswers, 0);
        expect(completedSummary.accuracyPercentage, 100.0);
        expect(completedSummary.starRating, 3);
        expect(completedSummary.maxStreak, 2);

        final restoredSummary = GameResult.fromJson(completedSummary.toJson());
        expect(restoredSummary.totalScore, completedSummary.totalScore);
        expect(restoredSummary.starRating, 3);
        expect(restoredSummary.completionStatus, GameSessionStatus.completed);

        // Game-over session when initial life is exhausted.
        final gameOverManager = GameSessionManager(
          repository: repo,
          generator: PuzzleGenerator(repository: repo, random: Random(7)),
        );
        await gameOverManager.startSession(
          const GameConfig(
            questionsPerSession: 2,
            initialLives: 1,
            difficulty: PuzzleDifficulty.easy,
            puzzleType: PuzzleType.pictureMatching,
            category: 'animals',
            requireImage: false,
          ),
        );
        gameOverManager.beginPlaying();
        final q = gameOverManager.currentQuestion!;
        final wrongId = q.prompt.options
            .firstWhere((o) => o.id != q.answerKey.correctOptionId)
            .id;
        gameOverManager.submitAnswer(selectedOptionId: wrongId);

        expect(gameOverManager.status, GameSessionStatus.gameOver);
        final gameOverResult = gameOverManager.buildResult();
        expect(gameOverResult.completionStatus, GameSessionStatus.gameOver);
        expect(gameOverResult.correctAnswers, 0);
        expect(gameOverResult.livesRemaining, 0);
        expect(gameOverResult.starRating, 0);
      },
    );
  });
}
