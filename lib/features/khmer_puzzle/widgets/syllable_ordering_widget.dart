import 'package:material_ui/material_ui.dart';

import '../../../l10n/khmer.dart';
import '../models/puzzle.dart';
import '../models/puzzle_enums.dart';
import '../models/puzzle_result.dart';
import '../services/puzzle_hint_service.dart';
import '../services/puzzle_validation_service.dart';
import '../utils/khmer_text_utils.dart';
import 'angkor_puzzle_theme.dart';
import 'hint_button.dart';
import 'puzzle_feedback_banner.dart';
import 'puzzle_header.dart';
import 'puzzle_progress.dart';
import 'puzzle_state_views.dart';
import 'puzzle_tactile_motion.dart';

/// Interactive Syllable Ordering puzzle widget using verified Khmer segments.
class SyllableOrderingWidget extends StatefulWidget {
  const SyllableOrderingWidget({
    super.key,
    required this.puzzle,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.onClose,
    this.onCompleted,
    this.onAnswerFeedback,
    this.onHintRequested,
    this.validator = const PuzzleValidationService(),
    this.hintService = const PuzzleHintService(),
    this.imageBuilder,
  });

  final Puzzle? puzzle;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final VoidCallback? onClose;
  final ValueChanged<PuzzleResult>? onCompleted;
  final ValueChanged<PuzzleResult>? onAnswerFeedback;
  final ValueChanged<HintResponse>? onHintRequested;
  final PuzzleValidationService validator;
  final PuzzleHintService hintService;
  final VocabularyImageBuilder? imageBuilder;

  @override
  State<SyllableOrderingWidget> createState() => _SyllableOrderingWidgetState();
}

class _SyllableOrderingWidgetState extends State<SyllableOrderingWidget> {
  /// Ordered list of tile indices from `puzzle.prompt.syllableChips`.
  /// Tracking indices (not raw text) lets repeated syllable tiles work cleanly.
  final List<int> _selectedTileIndices = [];
  int _attemptsUsed = 0;
  int _wrongShakeCount = 0;
  bool _isCompleted = false;
  PuzzleResult? _lastResult;
  HintSession? _hintSession;
  String? _activeHint;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  @override
  void didUpdateWidget(covariant SyllableOrderingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.puzzle?.id != widget.puzzle?.id) {
      _initSession();
    }
  }

  void _initSession() {
    _selectedTileIndices.clear();
    _attemptsUsed = 0;
    _wrongShakeCount = 0;
    _isCompleted = false;
    _lastResult = null;
    _activeHint = null;
    final puzzle = widget.puzzle;
    _hintSession = puzzle == null
        ? null
        : widget.hintService.startSession(
            target: puzzle.targetVocabulary,
            puzzleType: puzzle.type,
            difficulty: puzzle.difficulty,
          );
  }

  void _selectTile(int tileIndex) {
    final puzzle = widget.puzzle;
    final maxSlots =
        puzzle?.prompt.expectedTileCount ??
        puzzle?.prompt.syllableChips.length ??
        0;
    if (_isCompleted ||
        _selectedTileIndices.contains(tileIndex) ||
        _selectedTileIndices.length >= maxSlots) {
      return;
    }
    setState(() {
      _selectedTileIndices.add(tileIndex);
    });
  }

  void _removeSelectedAt(int slotPosition) {
    if (_isCompleted ||
        slotPosition < 0 ||
        slotPosition >= _selectedTileIndices.length) {
      return;
    }
    setState(() {
      _selectedTileIndices.removeAt(slotPosition);
    });
  }

  void _resetSelection() {
    if (_isCompleted || _selectedTileIndices.isEmpty) {
      return;
    }
    setState(() {
      _selectedTileIndices.clear();
      _lastResult = null;
    });
  }

  void _requestHint() {
    final session = _hintSession;
    if (session == null || _isCompleted) {
      return;
    }
    final response = session.requestNextHint();
    setState(() {
      if (response.hasHint) {
        _activeHint = response.text;
      }
    });
    widget.onHintRequested?.call(response);
  }

  void _submitOrder() {
    final puzzle = widget.puzzle;
    if (puzzle == null || _isCompleted || _selectedTileIndices.isEmpty) {
      return;
    }

    final chips = puzzle.prompt.syllableChips;
    final selectedSyllables = _selectedTileIndices
        .map((index) => chips[index])
        .toList();

    final nextAttempts = _attemptsUsed + 1;
    final result = widget.validator.validateSubmission(
      puzzle: puzzle,
      selectedSyllables: selectedSyllables,
      attempts: nextAttempts,
      hintsUsed: _hintSession?.hintsUsed ?? 0,
      alreadySolved: _isCompleted,
    );

    if (result.validationStatus == AnswerValidationStatus.invalidInput) {
      setState(() => _lastResult = result);
      widget.onAnswerFeedback?.call(result);
      return;
    }
    final outOfAttempts =
        !result.isSolved && nextAttempts >= puzzle.prompt.maxAttempts;

    setState(() {
      _attemptsUsed = nextAttempts;
      _lastResult = result;
      if (!result.isSolved) {
        _wrongShakeCount++;
      }
      if (result.isSolved || outOfAttempts) {
        _isCompleted = true;
      }
    });

    widget.onAnswerFeedback?.call(result);
    if (result.isSolved || outOfAttempts) {
      widget.onCompleted?.call(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final khmer = usesKhmer(context);
    if (widget.isLoading) {
      return const PuzzleLoadingView();
    }
    if (widget.errorMessage != null) {
      return PuzzleErrorView(
        message: widget.errorMessage!,
        onRetry: widget.onRetry,
        onClose: widget.onClose,
      );
    }

    final puzzle = widget.puzzle;
    if (puzzle == null) {
      return PuzzleErrorView(
        message: khmer
            ? 'មិនមានល្បែងរៀបព្យាង្គទេ។'
            : 'No Syllable Ordering puzzle is available.',
        onRetry: widget.onRetry,
        onClose: widget.onClose,
      );
    }

    final prompt = puzzle.prompt;
    final meaning = khmer
        ? puzzle.targetVocabulary.definitionKm
        : prompt.promptText;
    final chips = prompt.syllableChips;
    final isShortWordMode = prompt.type == PuzzleType.shortWordBuilding;
    final targetSlotCount = prompt.expectedTileCount ?? chips.length;
    final maxHints = prompt.maxHints;
    final hintsUsed = _hintSession?.hintsUsed ?? 0;
    final remainingHints = (maxHints - hintsUsed).clamp(0, maxHints);
    final angkor = AngkorPuzzleTheme.of(context);
    final isSolved = _isCompleted && (_lastResult?.isSolved ?? false);
    final joinedPreview = _selectedTileIndices
        .map((index) => chips[index])
        .join();
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final showShortWordImage =
        isShortWordMode && prompt.promptImagePath.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth.clamp(280.0, 680.0);
        final imageSideBySide = showShortWordImage && contentWidth >= 460;

        Widget buildMeaningCard() => Container(
          decoration: BoxDecoration(
            color: angkor.stoneTile,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: angkor.sandstoneBorder, width: 1.5),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                khmer ? 'និយមន័យ' : 'Target meaning',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: angkor.mutedInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                meaning,
                style: KhmerTextUtils.khmerTextStyle(
                  Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: angkor.inkText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );

        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: contentWidth,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PuzzleHeader(
                    title: isShortWordMode
                        ? (khmer ? 'បង្កើតពាក្យខ្លី' : 'Build Short Word')
                        : (khmer ? 'រៀបព្យាង្គ' : 'Syllable Ordering'),
                    difficulty: prompt.difficulty,
                    instruction: khmer
                        ? (isShortWordMode
                              ? 'ផ្គុំព្យញ្ជនៈ និងស្រៈដើម្បីបង្កើតពាក្យខ្លី។'
                              : 'រៀបព្យាង្គតាមលំដាប់ដើម្បីបង្កើតជាពាក្យ។')
                        : prompt.instruction,
                    onClosePressed: widget.onClose,
                  ),
                  PuzzleProgress(
                    attemptsUsed: _attemptsUsed,
                    maxAttempts: prompt.maxAttempts,
                    completedSteps: _selectedTileIndices.length,
                    totalSteps: targetSlotCount,
                    stepLabel: khmer
                        ? (isShortWordMode
                              ? 'ផ្នែកដែលបានរៀប'
                              : 'ព្យាង្គដែលបានរៀប')
                        : (isShortWordMode
                              ? 'Tiles placed'
                              : 'Syllables placed'),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showShortWordImage && meaning.isNotEmpty)
                          imageSideBySide
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 120,
                                      height: 96,
                                      child: VocabularyImageFrame(
                                        imagePath: prompt.promptImagePath,
                                        semanticLabel: meaning,
                                        imageBuilder: widget.imageBuilder,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(child: buildMeaningCard()),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      height: 112,
                                      child: VocabularyImageFrame(
                                        imagePath: prompt.promptImagePath,
                                        semanticLabel: meaning,
                                        imageBuilder: widget.imageBuilder,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    buildMeaningCard(),
                                  ],
                                )
                        else if (meaning.isNotEmpty)
                          buildMeaningCard(),
                        const SizedBox(height: 16),
                        Text(
                          khmer ? 'ពាក្យរបស់អ្នក' : 'Your word',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: angkor.inkText,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 8),
                        TactileShakeWrapper(
                          shakeCount: _wrongShakeCount,
                          child: AnimatedContainer(
                            duration: disableAnimations
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            constraints: const BoxConstraints(minHeight: 76),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isSolved
                                  ? angkor.stoneMatched.withValues(alpha: 0.45)
                                  : angkor.recessedTray,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSolved
                                    ? angkor.mossAccent
                                    : (_selectedTileIndices.isNotEmpty
                                          ? angkor.goldAccent
                                          : angkor.sandstoneBorder),
                                width:
                                    isSolved || _selectedTileIndices.isNotEmpty
                                    ? 2
                                    : 1.5,
                              ),
                            ),
                            child: _selectedTileIndices.isEmpty
                                ? Center(
                                    child: Text(
                                      khmer
                                          ? (isShortWordMode
                                                ? 'ចុចព្យញ្ជនៈ និងស្រៈតាមលំដាប់។'
                                                : 'ចុចព្យាង្គខាងក្រោមតាមលំដាប់។')
                                          : (isShortWordMode
                                                ? 'Tap consonant and vowel tiles in order'
                                                : 'Tap syllables below in order'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(color: angkor.mutedInk),
                                    ),
                                  )
                                : Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (isShortWordMode)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSolved
                                                ? angkor.mossAccent.withValues(
                                                    alpha: 0.16,
                                                  )
                                                : angkor.goldAccent.withValues(
                                                    alpha: 0.16,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            joinedPreview,
                                            style:
                                                KhmerTextUtils.khmerTextStyle(
                                                  Theme.of(context)
                                                      .textTheme
                                                      .titleLarge
                                                      ?.copyWith(
                                                        color: angkor.inkText,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                          ),
                                        ),
                                      for (
                                        var pos = 0;
                                        pos < _selectedTileIndices.length;
                                        pos++
                                      )
                                        _SyllableTileButton(
                                          key: ValueKey(
                                            'selected_${_selectedTileIndices[pos]}',
                                          ),
                                          label:
                                              chips[_selectedTileIndices[pos]],
                                          selected: true,
                                          solved: isSolved,
                                          enabled: !_isCompleted,
                                          onTap: () => _removeSelectedAt(pos),
                                        ),
                                      if (isShortWordMode &&
                                          _selectedTileIndices.length <
                                              targetSlotCount)
                                        for (
                                          var slot =
                                              _selectedTileIndices.length;
                                          slot < targetSlotCount;
                                          slot++
                                        )
                                          Container(
                                            key: Key('empty_slot_$slot'),
                                            constraints: const BoxConstraints(
                                              minWidth: 52,
                                              minHeight: 48,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: angkor.parchmentSurface
                                                  .withValues(alpha: 0.65),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: angkor.sandstoneBorder,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: Center(
                                              widthFactor: 1,
                                              child: Text(
                                                '?',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      color: angkor.mutedInk,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                          ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          khmer
                              ? (isShortWordMode
                                    ? 'ផ្នែកសម្រាប់ជ្រើសរើស'
                                    : 'ព្យាង្គសម្រាប់ជ្រើសរើស')
                              : (isShortWordMode
                                    ? 'Available tiles'
                                    : 'Available syllables'),
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: angkor.inkText,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (var i = 0; i < chips.length; i++)
                              _SyllableTileButton(
                                key: ValueKey('bank_$i'),
                                label: chips[i],
                                selected: false,
                                solved: false,
                                enabled:
                                    !_isCompleted &&
                                    !_selectedTileIndices.contains(i) &&
                                    _selectedTileIndices.length <
                                        targetSlotCount,
                                onTap: () => _selectTile(i),
                              ),
                          ],
                        ),
                        if (_activeHint != null) ...[
                          const SizedBox(height: 14),
                          PuzzleHintBanner(
                            hintText: _activeHint!,
                            hintNumber: hintsUsed,
                            maxHints: maxHints,
                            isExhausted: remainingHints == 0,
                          ),
                        ],
                        if (_lastResult != null) ...[
                          const SizedBox(height: 14),
                          PuzzleFeedbackBanner.forAnswer(
                            context: context,
                            result: _lastResult!,
                            finished: _isCompleted,
                            exampleKm: puzzle.targetVocabulary.exampleKm,
                            remainingAttempts:
                                (prompt.maxAttempts - _attemptsUsed).clamp(
                                  0,
                                  prompt.maxAttempts,
                                ),
                            maxAttempts: prompt.maxAttempts,
                          ),
                        ],
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            HintButton(
                              remainingHints: remainingHints,
                              maxHints: maxHints,
                              enabled: !_isCompleted,
                              onPressed: _requestHint,
                            ),
                            OutlinedButton.icon(
                              onPressed:
                                  (!_isCompleted &&
                                      _selectedTileIndices.isNotEmpty)
                                  ? _resetSelection
                                  : null,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(100, 48),
                                foregroundColor: angkor.inkText,
                                backgroundColor: angkor.stoneTile,
                                side: BorderSide(
                                  color: angkor.sandstoneBorder,
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.refresh),
                              label: Text(khmer ? 'រៀបឡើងវិញ' : 'Reset'),
                            ),
                            FilledButton(
                              onPressed:
                                  (!_isCompleted &&
                                      _selectedTileIndices.isNotEmpty)
                                  ? _submitOrder
                                  : null,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(132, 48),
                                backgroundColor:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? angkor.goldAccent
                                    : const Color(0xFFF1CE7F),
                                foregroundColor:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? angkor.parchmentSurface
                                    : const Color(0xFF10281D),
                                side: BorderSide(
                                  color: angkor.goldAccent,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                khmer ? 'ពិនិត្យចម្លើយ' : 'Check Answer',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SyllableTileButton extends StatelessWidget {
  const _SyllableTileButton({
    super.key,
    required this.label,
    required this.selected,
    required this.solved,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool solved;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final angkor = AngkorPuzzleTheme.of(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final Color backgroundColor;
    final Color borderColor;
    final Color textColor;

    if (solved && selected) {
      backgroundColor = angkor.stoneMatched;
      borderColor = angkor.mossAccent;
      textColor = angkor.inkText;
    } else if (selected) {
      backgroundColor = angkor.stoneSelected;
      borderColor = angkor.goldAccent;
      textColor = angkor.inkText;
    } else if (enabled) {
      backgroundColor = angkor.stoneTile;
      borderColor = angkor.sandstoneBorder;
      textColor = angkor.inkText;
    } else {
      backgroundColor = angkor.recessedTray;
      borderColor = angkor.sandstoneBorder.withValues(alpha: 0.45);
      textColor = angkor.mutedInk.withValues(alpha: 0.45);
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: usesKhmer(context)
          ? selected
                ? 'ដកព្យាង្គ $label ចេញ'
                : 'ជ្រើសព្យាង្គ $label'
          : selected
          ? 'Remove syllable $label'
          : 'Select syllable $label',
      child: TactilePressScale(
        enabled: enabled,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            enableFeedback: false,
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
              child: AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: borderColor,
                    width: (selected || solved) ? 2 : 1.5,
                  ),
                  boxShadow: (enabled || selected)
                      ? [
                          BoxShadow(
                            color: angkor.stoneShadow.withValues(
                              alpha: selected ? 0.35 : 0.28,
                            ),
                            offset: const Offset(0, 3),
                            blurRadius: 0,
                          ),
                        ]
                      : null,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                child: Center(
                  widthFactor: 1,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: KhmerTextUtils.khmerTextStyle(
                          Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (selected && !solved && enabled) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.close,
                          size: 14,
                          color: textColor.withValues(alpha: 0.7),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
