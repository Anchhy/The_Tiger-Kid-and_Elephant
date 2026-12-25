import 'package:flutter/foundation.dart';

import '../models/puzzle.dart';
import '../models/puzzle_enums.dart';
import '../models/puzzle_result.dart';
import '../repositories/khmer_puzzle_repository.dart';
import '../services/puzzle_difficulty_service.dart';
import '../services/puzzle_generator.dart';
import '../services/puzzle_hint_service.dart';
import '../services/puzzle_validation_service.dart';
import '../services/puzzle_reward_service.dart';
import 'puzzle_completion_event.dart';
import 'puzzle_request.dart';

/// UI-safe presentation alias reusing [PuzzlePrompt] without duplication.
typedef PuzzlePresentation = PuzzlePrompt;

/// Optional M5/M1 score calculator invoked upon puzzle completion.
typedef PuzzleScoreCalculator = int Function(PuzzleResult result);

/// Structured error returned across module boundaries instead of raw crashes.
class PuzzleIntegrationError {
  const PuzzleIntegrationError({required this.code, required this.message});

  final String code;
  final String message;
}

/// Result of requesting a puzzle through [PuzzleIntegrationAdapter].
class PuzzleLoadOutcome {
  const PuzzleLoadOutcome._({this.puzzle, this.error});

  const PuzzleLoadOutcome.success(Puzzle puzzle) : this._(puzzle: puzzle);

  const PuzzleLoadOutcome.failure(PuzzleIntegrationError error)
    : this._(error: error);

  final Puzzle? puzzle;
  final PuzzleIntegrationError? error;

  bool get isSuccess => puzzle != null && error == null;
  PuzzlePresentation? get presentation => puzzle?.prompt;
}

/// Result of submitting an answer through [PuzzleIntegrationAdapter].
class PuzzleSubmissionOutcome {
  const PuzzleSubmissionOutcome._({
    this.result,
    this.completionEvent,
    this.error,
  });

  const PuzzleSubmissionOutcome.success({
    required PuzzleResult result,
    PuzzleCompletionEvent? completionEvent,
  }) : this._(result: result, completionEvent: completionEvent);

  const PuzzleSubmissionOutcome.failure(PuzzleIntegrationError error)
    : this._(error: error);

  final PuzzleResult? result;
  final PuzzleCompletionEvent? completionEvent;
  final PuzzleIntegrationError? error;

  bool get isSuccess => result != null && error == null;
}

/// Clean boundary adapter connecting M1 level requests, M4 UI, and M5 state.
class PuzzleIntegrationAdapter {
  factory PuzzleIntegrationAdapter({
    required KhmerPuzzleRepository repository,
    PuzzleDifficultyService? difficultyService,
    PuzzleGenerator? generator,
    PuzzleValidationService? validator,
    PuzzleHintService? hintService,
    PuzzleScoreCalculator? scoreCalculator,
  }) {
    final resolvedDifficultyService =
        difficultyService ?? const PuzzleDifficultyService();
    return PuzzleIntegrationAdapter._(
      resolvedDifficultyService,
      generator ??
          PuzzleGenerator(
            repository: repository,
            difficultyService: resolvedDifficultyService,
          ),
      validator ?? const PuzzleValidationService(),
      hintService ??
          PuzzleHintService(difficultyService: resolvedDifficultyService),
      scoreCalculator,
    );
  }

  PuzzleIntegrationAdapter._(
    this.difficultyService,
    this._generator,
    this._validator,
    this._hintService,
    this.scoreCalculator,
  );

  final PuzzleDifficultyService difficultyService;
  final PuzzleGenerator _generator;
  final PuzzleValidationService _validator;
  final PuzzleHintService _hintService;
  final PuzzleScoreCalculator? scoreCalculator;
  // Weak keys allow each loaded round to be collected after navigation.
  final _completed = Expando<bool>();
  final _matched = Expando<Set<String>>();
  final Set<String> _askedVocabularyIds = {};

  /// Read-only snapshot of vocabulary IDs already served in non-repeating flows.
  Set<String> get askedVocabularyIds =>
      Set<String>.unmodifiable(_askedVocabularyIds);

  /// Clears tracked vocabulary history so non-repeating draws can start fresh.
  void resetAskedHistory() => _askedVocabularyIds.clear();

  /// Loads a curated question by gate ID or one-based checkpoint order.
  /// An invalid selector never falls back to a random question.
  Future<PuzzleLoadOutcome> loadPuzzleForCheckpoint({
    required String levelId,
    String? gateId,
    int? checkpointOrder,
    bool useKhmerDefinitions = false,
    Set<String> excludeVocabularyIds = const {},
    bool avoidRepeats = false,
  }) async {
    final request = difficultyService.buildRequestForCheckpoint(
      levelId: levelId,
      gateId: gateId,
      checkpointOrder: checkpointOrder,
    );
    if (request == null) {
      return const PuzzleLoadOutcome.failure(
        PuzzleIntegrationError(
          code: 'INVALID_REQUEST',
          message:
              'Provide an assigned level and either a valid gate ID or checkpoint order.',
        ),
      );
    }
    return loadPuzzle(
      request,
      useKhmerDefinitions: useKhmerDefinitions,
      excludeVocabularyIds: excludeVocabularyIds,
      avoidRepeats: avoidRepeats,
    );
  }

  /// Generates a puzzle calibrated for [levelId] via [difficultyService].
  Future<PuzzleLoadOutcome> loadPuzzleForLevel({
    required String levelId,
    PuzzleType? puzzleType,
    PuzzleDifficulty? difficultyOverride,
    String? categoryOverride,
    bool includePreferredCategory = true,
    PuzzleRequestConfig configuration = const PuzzleRequestConfig(),
    bool useKhmerDefinitions = false,
    Set<String> excludeVocabularyIds = const {},
    bool avoidRepeats = false,
  }) {
    final request = difficultyService.buildRequestForLevel(
      levelId: levelId,
      puzzleType: puzzleType,
      difficultyOverride: difficultyOverride,
      categoryOverride: categoryOverride,
      includePreferredCategory: includePreferredCategory,
      configuration: configuration,
    );
    return loadPuzzle(
      request,
      useKhmerDefinitions: useKhmerDefinitions,
      excludeVocabularyIds: excludeVocabularyIds,
      avoidRepeats: avoidRepeats,
    );
  }

  /// Parses an untyped M1/M5 JSON map and loads a puzzle safely.
  Future<PuzzleLoadOutcome> loadPuzzleFromJson(
    Map<String, dynamic> levelConfig,
  ) async {
    final PuzzleRequest request;
    try {
      request = PuzzleRequest.fromJson(levelConfig);
    } on PuzzleRequestException catch (e) {
      return PuzzleLoadOutcome.failure(
        PuzzleIntegrationError(code: e.code, message: e.message),
      );
    }
    return loadPuzzle(request);
  }

  /// Validates [request] and generates a puzzle with structured error handling.
  Future<PuzzleLoadOutcome> loadPuzzle(
    PuzzleRequest request, {
    bool useKhmerDefinitions = false,
    Set<String> excludeVocabularyIds = const {},
    bool avoidRepeats = false,
  }) async {
    try {
      request.validate();
      final combinedExclusions = <String>{
        ...excludeVocabularyIds,
        if (avoidRepeats) ..._askedVocabularyIds,
      };
      final puzzle = await _generator.generate(
        type: request.puzzleType,
        difficulty: request.difficulty,
        category: request.category,
        targetVocabularyId: request.configuration.targetVocabularyId,
        excludeVocabularyIds: combinedExclusions,
        onlyVerifiedSpelling: request.configuration.onlyVerifiedSpelling,
        onlyVerifiedMeaning: request.configuration.onlyVerifiedMeaning,
        requireVerifiedSyllables:
            request.configuration.requireVerifiedSyllables,
        requireImage: request.configuration.requireImage,
        useKhmerDefinitions: useKhmerDefinitions,
      );
      if (avoidRepeats) {
        _recordAsked(puzzle);
      }
      return PuzzleLoadOutcome.success(puzzle);
    } on PuzzleRequestException catch (e) {
      return PuzzleLoadOutcome.failure(
        PuzzleIntegrationError(code: e.code, message: e.message),
      );
    } on PuzzleGenerationException catch (e) {
      return PuzzleLoadOutcome.failure(
        PuzzleIntegrationError(
          code: 'INSUFFICIENT_VOCABULARY',
          message: e.message,
        ),
      );
    } on FormatException catch (e) {
      return PuzzleLoadOutcome.failure(
        PuzzleIntegrationError(
          code: 'VOCABULARY_LOAD_ERROR',
          message: e.message,
        ),
      );
    } on FlutterError {
      return const PuzzleLoadOutcome.failure(
        PuzzleIntegrationError(
          code: 'VOCABULARY_LOAD_ERROR',
          message: 'The bundled Khmer vocabulary could not be loaded.',
        ),
      );
    } on Exception catch (e) {
      return PuzzleLoadOutcome.failure(
        PuzzleIntegrationError(code: 'LOAD_ERROR', message: e.toString()),
      );
    }
  }

  void _recordAsked(Puzzle puzzle) {
    final ids = puzzle.type == PuzzleType.wordMatching
        ? puzzle.prompt.options
              .map((o) => puzzle.answerKey.itemsByOptionId[o.id]?.id)
              .whereType<String>()
              .toList(growable: false)
        : [puzzle.targetVocabulary.id];
    if (ids.isNotEmpty && ids.every(_askedVocabularyIds.contains)) {
      _askedVocabularyIds.clear();
    }
    _askedVocabularyIds.addAll(ids);
  }

  /// Creates a progressive non-repeating [HintSession] for [puzzle].
  HintSession startHintSession(Puzzle puzzle) {
    return _hintService.startSession(
      target: puzzle.targetVocabulary,
      puzzleType: puzzle.type,
      difficulty: puzzle.difficulty,
    );
  }

  /// Requests the next progressive hint from [session].
  HintResponse requestHint(HintSession session) {
    return session.requestNextHint();
  }

  /// Builds the same terminal payload for widget and headless rounds.
  PuzzleCompletionEvent completionFor({
    required String levelId,
    required PuzzleResult result,
    required int maxAttempts,
    Puzzle? round,
    int currentStreak = 0,
    PuzzleScoreCalculator? overrideScore,
    PuzzleRewardService rewards = const PuzzleRewardService(),
  }) {
    final reward = rewards.calculate(
      result,
      currentStreak: currentStreak,
      maxAttempts: maxAttempts,
      scoreCalculator: overrideScore ?? scoreCalculator,
    );
    return PuzzleCompletionEvent.fromResult(
      levelId: levelId,
      result: result,
      // The last matched pair need not be the word assigned to this gate.
      roundVocabularyId: round?.type == PuzzleType.wordMatching
          ? round?.targetVocabulary.id
          : null,
      isCompleted: true,
      reward: reward,
    );
  }

  /// Only a solved round or a final valid wrong answer produces an event.
  PuzzleSubmissionOutcome submitAnswer({
    required PuzzleRequest request,
    required Puzzle puzzle,
    String? selectedOptionId,
    String? leftOptionId,
    String? rightOptionId,
    List<String>? selectedSyllables,
    Set<String> completedPairIds = const {},
    int attempts = 1,
    int hintsUsed = 0,
    bool alreadyCompleted = false,
    int currentStreak = 0,
    PuzzleRewardService rewards = const PuzzleRewardService(),
  }) {
    if (puzzle.id.trim().isEmpty) {
      return const PuzzleSubmissionOutcome.failure(
        PuzzleIntegrationError(
          code: 'UNKNOWN_PUZZLE_ID',
          message: 'Unknown puzzle ID.',
        ),
      );
    }

    final matched = {...?_matched[puzzle], ...completedPairIds};
    final result = _validator.validateSubmission(
      puzzle: puzzle,
      selectedOptionId: selectedOptionId,
      leftOptionId: leftOptionId,
      rightOptionId: rightOptionId,
      selectedSyllables: selectedSyllables,
      completedPairIds: matched,
      attempts: attempts,
      hintsUsed: hintsUsed,
      alreadySolved: alreadyCompleted || _completed[puzzle] == true,
    );

    final outOfAttempts =
        result.validationStatus == AnswerValidationStatus.incorrect &&
        attempts == puzzle.prompt.maxAttempts;
    final roundSolved =
        result.isSolved &&
        (puzzle.type != PuzzleType.wordMatching ||
            matched.length + 2 == puzzle.prompt.options.length * 2);
    if (result.isSolved && !roundSolved) {
      _matched[puzzle] = matched
        ..addAll([leftOptionId!.trim(), rightOptionId!.trim()]);
    }
    PuzzleCompletionEvent? completionEvent;
    if (!result.isDuplicate && (roundSolved || outOfAttempts)) {
      completionEvent = completionFor(
        levelId: request.levelId,
        result: result,
        maxAttempts: puzzle.prompt.maxAttempts,
        round: request.configuration.targetVocabularyId == null ? null : puzzle,
        currentStreak: currentStreak,
        rewards: rewards,
      );
      _completed[puzzle] = true;
    }
    return PuzzleSubmissionOutcome.success(
      result: completionEvent == null
          ? result
          : result.withScore(completionEvent.score!),
      completionEvent: completionEvent,
    );
  }
}
