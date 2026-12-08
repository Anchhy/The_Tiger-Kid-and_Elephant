import 'package:material_ui/material_ui.dart';

import '../integration/puzzle_completion_event.dart';
import '../integration/puzzle_integration_adapter.dart';
import '../integration/puzzle_request.dart';
import '../models/puzzle_enums.dart';
import '../models/puzzle_result.dart';
import '../repositories/khmer_puzzle_repository.dart';
import '../services/puzzle_hint_service.dart';
import '../widgets/puzzle_state_views.dart';
import 'khmer_puzzle_screen.dart';

/// Public entry-point screen for launching a Word Matching puzzle directly or
/// from a [PuzzleRequest] / Flame overlay via [WordMatchingScreen.showAsOverlay].
class WordMatchingScreen extends StatelessWidget {
  const WordMatchingScreen({
    super.key,
    required this.difficulty,
    this.levelId = 'standalone_word_matching',
    this.repository,
    this.adapter,
    this.category,
    this.targetVocabularyId,
    this.requireVerifiedSyllables = true,
    this.requireImage = false,
    this.onlyVerifiedSpelling = false,
    this.onlyVerifiedMeaning = false,
    this.scoreCalculator,
    this.onCompleted,
    this.onCompletionEvent,
    this.onAnswerFeedback,
    this.onPairMatched,
    this.onHintRequested,
    this.onLoadError,
    this.onClose,
    this.imageBuilder,
  });

  /// Creates a [WordMatchingScreen] directly from a Word Matching
  /// [PuzzleRequest] emitted by M1 level configs or M2/M5 gameplay triggers.
  WordMatchingScreen.fromRequest({
    super.key,
    required PuzzleRequest request,
    this.repository,
    this.adapter,
    this.scoreCalculator,
    this.onCompleted,
    this.onCompletionEvent,
    this.onAnswerFeedback,
    this.onPairMatched,
    this.onHintRequested,
    this.onLoadError,
    this.onClose,
    this.imageBuilder,
  }) : assert(
         request.puzzleType == PuzzleType.wordMatching,
         'WordMatchingScreen.fromRequest requires PuzzleType.wordMatching.',
       ),
       levelId = request.levelId,
       difficulty = request.difficulty,
       category = request.category,
       targetVocabularyId = request.configuration.targetVocabularyId,
       requireVerifiedSyllables =
           request.configuration.requireVerifiedSyllables,
       requireImage = request.configuration.requireImage,
       onlyVerifiedSpelling = request.configuration.onlyVerifiedSpelling,
       onlyVerifiedMeaning = request.configuration.onlyVerifiedMeaning;

  final String levelId;
  final PuzzleDifficulty difficulty;
  final KhmerPuzzleRepository? repository;
  final PuzzleIntegrationAdapter? adapter;
  final String? category;
  final String? targetVocabularyId;
  final bool requireVerifiedSyllables;
  final bool requireImage;
  final bool onlyVerifiedSpelling;
  final bool onlyVerifiedMeaning;
  final PuzzleScoreCalculator? scoreCalculator;
  final ValueChanged<PuzzleResult>? onCompleted;
  final ValueChanged<PuzzleCompletionEvent>? onCompletionEvent;
  final ValueChanged<PuzzleResult>? onAnswerFeedback;
  final ValueChanged<PuzzleResult>? onPairMatched;
  final ValueChanged<HintResponse>? onHintRequested;
  final ValueChanged<PuzzleIntegrationError>? onLoadError;
  final VoidCallback? onClose;
  final VocabularyImageBuilder? imageBuilder;

  /// Effective M3 [PuzzleRequest] represented by this Word Matching screen.
  PuzzleRequest get effectiveRequest => PuzzleRequest(
    levelId: levelId,
    puzzleType: PuzzleType.wordMatching,
    difficulty: difficulty,
    category: category,
    configuration: PuzzleRequestConfig(
      targetVocabularyId: targetVocabularyId,
      requireVerifiedSyllables: requireVerifiedSyllables,
      requireImage: requireImage,
      onlyVerifiedSpelling: onlyVerifiedSpelling,
      onlyVerifiedMeaning: onlyVerifiedMeaning,
    ),
  );

  /// Launches a Word Matching [request] as an Angkor-styled modal overlay
  /// suitable for Flame `GameScreen` checkpoints, returning the emitted
  /// [PuzzleCompletionEvent] when the overlay closes.
  static Future<PuzzleCompletionEvent?> showAsOverlay(
    BuildContext context, {
    required PuzzleRequest request,
    KhmerPuzzleRepository? repository,
    PuzzleIntegrationAdapter? adapter,
    PuzzleScoreCalculator? scoreCalculator,
    ValueChanged<PuzzleCompletionEvent>? onCompletionEvent,
    ValueChanged<PuzzleResult>? onAnswerFeedback,
    ValueChanged<PuzzleResult>? onPairMatched,
    ValueChanged<HintResponse>? onHintRequested,
    ValueChanged<PuzzleIntegrationError>? onLoadError,
    VocabularyImageBuilder? imageBuilder,
  }) {
    assert(
      request.puzzleType == PuzzleType.wordMatching,
      'WordMatchingScreen.showAsOverlay requires PuzzleType.wordMatching.',
    );

    final normalizedRequest = request.puzzleType == PuzzleType.wordMatching
        ? request
        : PuzzleRequest(
            levelId: request.levelId,
            puzzleType: PuzzleType.wordMatching,
            difficulty: request.difficulty,
            category: request.category,
            configuration: request.configuration,
          );

    return KhmerPuzzleScreen.showAsDialog(
      context,
      request: normalizedRequest,
      repository: repository,
      adapter: adapter,
      scoreCalculator: scoreCalculator,
      onCompletionEvent: onCompletionEvent,
      onAnswerFeedback: onAnswerFeedback,
      onPairMatched: onPairMatched,
      onHintRequested: onHintRequested,
      onLoadError: onLoadError,
      imageBuilder: imageBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    return KhmerPuzzleScreen(
      levelId: levelId,
      puzzleType: PuzzleType.wordMatching,
      difficulty: difficulty,
      repository: repository,
      adapter: adapter,
      category: category,
      targetVocabularyId: targetVocabularyId,
      requireVerifiedSyllables: requireVerifiedSyllables,
      requireImage: requireImage,
      onlyVerifiedSpelling: onlyVerifiedSpelling,
      onlyVerifiedMeaning: onlyVerifiedMeaning,
      scoreCalculator: scoreCalculator,
      onCompleted: onCompleted,
      onCompletionEvent: onCompletionEvent,
      onAnswerFeedback: onAnswerFeedback,
      onPairMatched: onPairMatched,
      onHintRequested: onHintRequested,
      onLoadError: onLoadError,
      onClose: onClose,
      imageBuilder: imageBuilder,
    );
  }
}
