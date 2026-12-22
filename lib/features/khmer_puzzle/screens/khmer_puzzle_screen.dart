import 'package:material_ui/material_ui.dart';

import '../../../l10n/khmer.dart';
import '../../../services/game_audio.dart';
import '../../../ui/feedback_pop.dart';
import '../integration/puzzle_completion_event.dart';
import '../integration/puzzle_integration_adapter.dart';
import '../integration/puzzle_request.dart';
import '../models/puzzle.dart';
import '../models/puzzle_enums.dart';
import '../models/puzzle_result.dart';
import '../repositories/khmer_puzzle_repository.dart';
import '../services/puzzle_hint_service.dart';
import '../services/puzzle_validation_service.dart';
import '../widgets/puzzle_outcome_overlays.dart';
import '../widgets/angkor_puzzle_theme.dart';
import '../widgets/picture_matching_widget.dart';
import '../widgets/puzzle_state_views.dart';
import '../widgets/syllable_ordering_widget.dart';
import '../widgets/word_matching_widget.dart';

/// Public entry-point screen for launching any M3 Khmer puzzle mode.
///
/// External modules (such as M2 gameplay checkpoints or M5 navigation) can
/// push or embed this widget directly, construct it from a [PuzzleRequest] via
/// [KhmerPuzzleScreen.fromRequest], or show it over a Flame scene via
/// [KhmerPuzzleScreen.showAsDialog].
class KhmerPuzzleScreen extends StatefulWidget {
  const KhmerPuzzleScreen({
    super.key,
    required this.puzzleType,
    required this.difficulty,
    this.levelId = 'standalone_puzzle',
    this.repository,
    this.adapter,
    this.category,
    this.targetVocabularyId,
    this.requireVerifiedSyllables = true,
    this.requireImage = false,
    this.onlyVerifiedSpelling = false,
    this.onlyVerifiedMeaning = false,
    this.scoreCalculator,
    this.currentStreak = 0,
    this.onCompleted,
    this.onCompletionEvent,
    this.onAnswerFeedback,
    this.onPairMatched,
    this.onHintRequested,
    this.onLoadError,
    this.onClose,
    this.completionActionLabel,
    this.imageBuilder,
  });

  /// Creates a [KhmerPuzzleScreen] directly from an M1/M5 [PuzzleRequest].
  KhmerPuzzleScreen.fromRequest({
    super.key,
    required PuzzleRequest request,
    this.repository,
    this.adapter,
    this.scoreCalculator,
    this.currentStreak = 0,
    this.onCompleted,
    this.onCompletionEvent,
    this.onAnswerFeedback,
    this.onPairMatched,
    this.onHintRequested,
    this.onLoadError,
    this.onClose,
    this.completionActionLabel,
    this.imageBuilder,
  }) : levelId = request.levelId,
       puzzleType = request.puzzleType,
       difficulty = request.difficulty,
       category = request.category,
       targetVocabularyId = request.configuration.targetVocabularyId,
       requireVerifiedSyllables =
           request.configuration.requireVerifiedSyllables,
       requireImage = request.configuration.requireImage,
       onlyVerifiedSpelling = request.configuration.onlyVerifiedSpelling,
       onlyVerifiedMeaning = request.configuration.onlyVerifiedMeaning;

  final String levelId;
  final PuzzleType puzzleType;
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
  final int currentStreak;
  final ValueChanged<PuzzleResult>? onCompleted;
  final ValueChanged<PuzzleCompletionEvent>? onCompletionEvent;
  final ValueChanged<PuzzleResult>? onAnswerFeedback;
  final ValueChanged<PuzzleResult>? onPairMatched;
  final ValueChanged<HintResponse>? onHintRequested;
  final ValueChanged<PuzzleIntegrationError>? onLoadError;
  final VoidCallback? onClose;

  /// Optional return action displayed once the puzzle has ended.
  final String? completionActionLabel;
  final VocabularyImageBuilder? imageBuilder;

  /// Effective M3 [PuzzleRequest] represented by this screen configuration.
  PuzzleRequest get effectiveRequest => PuzzleRequest(
    levelId: levelId,
    puzzleType: puzzleType,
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

  /// Launches [request] as an Angkor-styled modal overlay suitable for
  /// Flame `GameScreen` checkpoints, returning the emitted
  /// [PuzzleCompletionEvent] when the player closes the overlay.
  static Future<PuzzleCompletionEvent?> showAsDialog(
    BuildContext context, {
    required PuzzleRequest request,
    KhmerPuzzleRepository? repository,
    PuzzleIntegrationAdapter? adapter,
    PuzzleScoreCalculator? scoreCalculator,
    int currentStreak = 0,
    ValueChanged<PuzzleCompletionEvent>? onCompletionEvent,
    ValueChanged<PuzzleResult>? onAnswerFeedback,
    ValueChanged<PuzzleResult>? onPairMatched,
    ValueChanged<HintResponse>? onHintRequested,
    ValueChanged<PuzzleIntegrationError>? onLoadError,
    VocabularyImageBuilder? imageBuilder,
  }) {
    PuzzleCompletionEvent? capturedEvent;

    return showDialog<PuzzleCompletionEvent?>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final palette = AngkorPuzzleTheme.of(context);
        return Theme(
          data: AngkorPuzzleTheme.storybookThemeData(),
          child: Dialog(
            backgroundColor: palette.parchmentSurface,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: palette.sandstoneBorder, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760, maxHeight: 580),
              child: KhmerPuzzleScreen.fromRequest(
                request: request,
                repository: repository,
                adapter: adapter,
                scoreCalculator: scoreCalculator,
                currentStreak: currentStreak,
                onCompletionEvent: (event) {
                  capturedEvent = event;
                  onCompletionEvent?.call(event);
                },
                onAnswerFeedback: onAnswerFeedback,
                onPairMatched: onPairMatched,
                onHintRequested: onHintRequested,
                onLoadError: onLoadError,
                imageBuilder: imageBuilder,
                onClose: () => Navigator.of(dialogContext).pop(capturedEvent),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  State<KhmerPuzzleScreen> createState() => _KhmerPuzzleScreenState();
}

class _KhmerPuzzleScreenState extends State<KhmerPuzzleScreen> {
  late KhmerPuzzleRepository _repository;
  late PuzzleIntegrationAdapter _adapter;

  Puzzle? _puzzle;
  bool _isLoading = true;
  PuzzleCompletionEvent? _completion;
  PuzzleResult? _result;
  String? _errorMessage;
  bool? _useKhmer;
  int _loadId = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final useKhmer = usesKhmer(context);
    if (_useKhmer != useKhmer) {
      _useKhmer = useKhmer;
      _initAndLoad();
    }
  }

  @override
  void didUpdateWidget(covariant KhmerPuzzleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.levelId != widget.levelId ||
        oldWidget.puzzleType != widget.puzzleType ||
        oldWidget.difficulty != widget.difficulty ||
        oldWidget.repository != widget.repository ||
        oldWidget.adapter != widget.adapter ||
        oldWidget.category != widget.category ||
        oldWidget.targetVocabularyId != widget.targetVocabularyId ||
        oldWidget.requireVerifiedSyllables != widget.requireVerifiedSyllables ||
        oldWidget.requireImage != widget.requireImage ||
        oldWidget.onlyVerifiedSpelling != widget.onlyVerifiedSpelling ||
        oldWidget.onlyVerifiedMeaning != widget.onlyVerifiedMeaning) {
      _initAndLoad();
    }
  }

  void _initAndLoad() {
    _repository = widget.repository ?? KhmerPuzzleRepository();
    _adapter =
        widget.adapter ??
        PuzzleIntegrationAdapter(
          repository: _repository,
          scoreCalculator: widget.scoreCalculator,
        );
    _loadPuzzle();
  }

  Future<void> _loadPuzzle() async {
    final loadId = ++_loadId;
    final useKhmer = _useKhmer == true;
    setState(() {
      _isLoading = true;
      _completion = null;
      _result = null;
      _errorMessage = null;
    });

    final outcome = await _adapter.loadPuzzle(
      widget.effectiveRequest,
      useKhmerDefinitions: useKhmer,
    );
    if (!mounted || loadId != _loadId) {
      return;
    }

    if (!outcome.isSuccess) {
      final error = outcome.error;
      setState(() {
        _puzzle = null;
        _errorMessage = useKhmer
            ? 'មិនអាចបើកល្បែងផ្គុំបានទេ។ សូមសាកម្ដងទៀត។'
            : error?.message ?? 'Failed to load puzzle.';
        _isLoading = false;
      });
      if (error != null) {
        widget.onLoadError?.call(error);
      }
      return;
    }

    setState(() {
      _puzzle = outcome.puzzle;
      _isLoading = false;
    });
  }

  void _answer(PuzzleResult result) {
    if (_completion == null &&
        !result.isDuplicate &&
        result.validationStatus != AnswerValidationStatus.invalidInput) {
      AudioScope.play(
        context,
        result.isSolved ? GameCue.correct : GameCue.incorrect,
      );
    }
    widget.onAnswerFeedback?.call(result);
  }

  void _handleCompleted(PuzzleResult result) {
    final puzzle = _puzzle;
    if (_completion != null ||
        puzzle == null ||
        result.isDuplicate ||
        result.validationStatus == AnswerValidationStatus.invalidInput) {
      return;
    }
    final event = _adapter.completionFor(
      levelId: widget.levelId,
      result: result,
      maxAttempts: puzzle.prompt.maxAttempts,
      round: widget.targetVocabularyId == null ? null : puzzle,
      currentStreak: widget.currentStreak,
      overrideScore: widget.scoreCalculator,
    );
    final scored = result.withScore(event.score!);
    setState(() {
      _completion = event;
      _result = scored;
    });
    widget.onCompleted?.call(scored);
    widget.onCompletionEvent?.call(event);
  }

  void _closeScreen() {
    AudioScope.play(context, GameCue.tap);
    if (widget.onClose != null) {
      widget.onClose!.call();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final event = _completion;
    // Embedded maze routes keep the finished board and their own return action.
    // Standalone puzzles and dialogs show the full victory card.
    final actionLabel = widget.completionActionLabel;
    if (event != null && event.isPassed && actionLabel == null) {
      final item = _puzzle!.type == PuzzleType.wordMatching
          ? _puzzle!.answerKey.itemsByOptionId.values.firstWhere(
              (v) => v.id == event.vocabularyId,
              orElse: () => _puzzle!.targetVocabulary,
            )
          : _puzzle!.targetVocabulary;
      return Scaffold(
        backgroundColor: AngkorPuzzleTheme.of(context).recessedTray,
        body: SafeArea(
          child: PuzzleVictoryView(
            result: _result!,
            reward: event.reward,
            khmerWord: item.khmerWord,
            englishMeaning: item.englishMeaning,
            onContinue: _closeScreen,
            continueLabel: _useKhmer == true ? 'បន្ត' : 'Continue',
          ),
        ),
      );
    }
    const validator = PuzzleValidationService();
    final hintService = PuzzleHintService(useKhmer: _useKhmer == true);

    final body = switch (widget.puzzleType) {
      PuzzleType.pictureMatching => PictureMatchingWidget(
        puzzle: _puzzle,
        isLoading: _isLoading,
        errorMessage: _errorMessage,
        onRetry: _loadPuzzle,
        onClose: _closeScreen,
        onCompleted: _handleCompleted,
        onAnswerFeedback: _answer,
        onHintRequested: widget.onHintRequested,
        validator: validator,
        hintService: hintService,
        imageBuilder: widget.imageBuilder,
      ),
      PuzzleType.wordMatching => WordMatchingWidget(
        puzzle: _puzzle,
        isLoading: _isLoading,
        errorMessage: _errorMessage,
        onRetry: _loadPuzzle,
        onClose: _closeScreen,
        onCompleted: _handleCompleted,
        onAnswerFeedback: _answer,
        onPairMatched: widget.onPairMatched,
        onHintRequested: widget.onHintRequested,
        validator: validator,
        hintService: hintService,
      ),
      PuzzleType.syllableOrdering ||
      PuzzleType.shortWordBuilding => SyllableOrderingWidget(
        puzzle: _puzzle,
        isLoading: _isLoading,
        errorMessage: _errorMessage,
        onRetry: _loadPuzzle,
        onClose: _closeScreen,
        onCompleted: _handleCompleted,
        onAnswerFeedback: _answer,
        onHintRequested: widget.onHintRequested,
        validator: validator,
        hintService: hintService,
        imageBuilder: widget.imageBuilder,
      ),
    };

    return Scaffold(
      body: SafeArea(child: body),
      bottomNavigationBar: event != null
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                children: [
                  FeedbackPop(
                    celebrate: event.isPassed,
                    child: PuzzleRewardSummary(
                      reward: event.reward!,
                      compact: true,
                    ),
                  ),
                  if (actionLabel != null)
                    FilledButton(
                      onPressed: _closeScreen,
                      child: Text(actionLabel),
                    ),
                ],
              ),
            )
          : null,
    );
  }
}
