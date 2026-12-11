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

/// Public entry-point screen for launching a Syllable Ordering puzzle directly
/// or from a [PuzzleRequest] / Flame overlay via
/// [SyllableOrderingScreen.showAsOverlay].
class SyllableOrderingScreen extends StatelessWidget {
  const SyllableOrderingScreen({
    super.key,
    required this.difficulty,
    this.levelId = 'standalone_syllable_ordering',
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
    this.onHintRequested,
    this.onLoadError,
    this.onClose,
    this.completionActionLabel,
    this.imageBuilder,
  });

  /// Creates a [SyllableOrderingScreen] directly from an M1/M2/M5
  /// [PuzzleRequest] with `PuzzleType.syllableOrdering`.
  SyllableOrderingScreen.fromRequest({
    super.key,
    required PuzzleRequest request,
    this.repository,
    this.adapter,
    this.scoreCalculator,
    this.onCompleted,
    this.onCompletionEvent,
    this.onAnswerFeedback,
    this.onHintRequested,
    this.onLoadError,
    this.onClose,
    this.completionActionLabel,
    this.imageBuilder,
  }) : assert(
         request.puzzleType == PuzzleType.syllableOrdering,
         'SyllableOrderingScreen.fromRequest requires PuzzleType.syllableOrdering.',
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
  final ValueChanged<HintResponse>? onHintRequested;
  final ValueChanged<PuzzleIntegrationError>? onLoadError;
  final VoidCallback? onClose;

  /// Optional return action displayed once the puzzle has ended.
  final String? completionActionLabel;
  final VocabularyImageBuilder? imageBuilder;

  /// Effective M3 [PuzzleRequest] represented by this Syllable Ordering screen.
  PuzzleRequest get effectiveRequest => PuzzleRequest(
    levelId: levelId,
    puzzleType: PuzzleType.syllableOrdering,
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

  /// Launches a Syllable Ordering [request] as an Angkor-styled modal overlay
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
    ValueChanged<HintResponse>? onHintRequested,
    ValueChanged<PuzzleIntegrationError>? onLoadError,
    VocabularyImageBuilder? imageBuilder,
  }) {
    assert(
      request.puzzleType == PuzzleType.syllableOrdering,
      'SyllableOrderingScreen.showAsOverlay requires PuzzleType.syllableOrdering.',
    );

    final normalizedRequest = request.puzzleType == PuzzleType.syllableOrdering
        ? request
        : PuzzleRequest(
            levelId: request.levelId,
            puzzleType: PuzzleType.syllableOrdering,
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
      onHintRequested: onHintRequested,
      onLoadError: onLoadError,
      imageBuilder: imageBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    return KhmerPuzzleScreen(
      levelId: levelId,
      puzzleType: PuzzleType.syllableOrdering,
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
      onHintRequested: onHintRequested,
      onLoadError: onLoadError,
      onClose: onClose,
      completionActionLabel: completionActionLabel,
      imageBuilder: imageBuilder,
    );
  }
}
