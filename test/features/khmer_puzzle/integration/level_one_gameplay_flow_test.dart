import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/ui/level_result_dialog.dart';

class _LevelOneGateHarnessGame extends FlameGame with LevelOutcomeEvents {
  _LevelOneGateHarnessGame({required this.requestPuzzle});

  final PuzzleLauncher requestPuzzle;
  final ValueNotifier<int> clearedGates = ValueNotifier<int>(0);
  final ValueNotifier<int> totalScore = ValueNotifier<int>(0);
  final Set<String> unlockedGateIds = <String>{};
  final Set<String> _rewardedPuzzleIds = <String>{};

  Future<bool> visitGate(String gateId) async {
    if (unlockedGateIds.contains(gateId)) {
      return true;
    }
    const difficultyService = PuzzleDifficultyService();
    final request = difficultyService.buildRequestForCheckpoint(
      levelId: firstLevelId,
      gateId: gateId,
    )!;
    final target = request.configuration.targetVocabularyId;
    final result = await requestPuzzle(request);

    // Mirrors VillageTrailGame._openGate acceptance rules exactly.
    if (result == null ||
        !result.isPassed ||
        result.levelId != firstLevelId ||
        result.puzzleType != request.puzzleType ||
        result.difficulty != request.difficulty ||
        (target != null && result.vocabularyId != target) ||
        result.attempts < 1 ||
        result.hintsUsed < 0 ||
        result.puzzleId.trim().isEmpty ||
        (result.score ?? 0) < 0 ||
        !_rewardedPuzzleIds.add(result.puzzleId)) {
      return false;
    }

    unlockedGateIds.add(gateId);
    clearedGates.value = unlockedGateIds.length;
    if (result.score case final score?) {
      totalScore.value += score;
    }
    return true;
  }

  void reachElephantIfUnlocked() {
    if (unlockedGateIds.length == 3) {
      reportOutcome(LevelOutcome.elephantReached);
    }
  }

  @override
  void onRemove() {
    clearedGates.dispose();
    totalScore.dispose();
    super.onRemove();
  }
}

void _expectKhmerOnlyVisibleText() {
  final latin = RegExp(r'[A-Za-z]');
  final offending = find.byType(Text).evaluate().where((element) {
    final text = element.widget as Text;
    return latin.hasMatch(text.data ?? text.textSpan?.toPlainText() ?? '');
  });
  expect(offending, isEmpty);
}

Future<void> _settleUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

Future<void> _tapVisibleText(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _settleUi(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final repository = KhmerPuzzleRepository();

  setUpAll(() async {
    await repository.getAllVocabulary();
    final fonts = FontLoader('Noto Sans Khmer')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Bold.ttf'));
    await fonts.load();
  });

  testWidgets(
    'Village Trail G1 Picture, G2 Word, G3 Short Word run in Khmer without repeats and unlock gates cleanly',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(640, 480));

      final adapter = PuzzleIntegrationAdapter(
        repository: repository,
        generator: PuzzleGenerator(repository: repository, random: Random(7)),
      );
      late _LevelOneGateHarnessGame harness;

      await tester.pumpWidget(
        MaterialApp(
          locale: khmerLocale,
          supportedLocales: const [khmerLocale],
          localizationsDelegates: khmerLocalizationDelegates,
          home: GameScreen(
            levelId: firstLevelId,
            gameFactory: (levelId, launchPuzzle) {
              harness = _LevelOneGateHarnessGame(requestPuzzle: launchPuzzle);
              return harness;
            },
            puzzleAdapter: adapter,
          ),
        ),
      );
      await _settleUi(tester);

      final seenVocabIds = <String>{};

      // Gate 1: Picture Matching (easy, Khmer, cow) — wrong answer -> retry -> unlock
      final g1Future = harness.visitGate('G1');
      await _settleUi(tester);
      expect(find.byType(PictureMatchingWidget), findsOneWidget);
      expect(find.text('ផ្គូផ្គងរូបភាព'), findsOneWidget);
      expect(find.text('ងាយ'), findsOneWidget);
      _expectKhmerOnlyVisibleText();

      final g1Puzzle = tester
          .widget<PictureMatchingWidget>(find.byType(PictureMatchingWidget))
          .puzzle!;
      expect(g1Puzzle.difficulty, PuzzleDifficulty.easy);
      for (final item in g1Puzzle.answerKey.itemsByOptionId.values) {
        expect(item.difficulty, PuzzleDifficulty.easy);
        expect(seenVocabIds.add(item.id), isTrue);
      }

      final wrongChoice = g1Puzzle.prompt.options.firstWhere(
        (o) => o.id != g1Puzzle.answerKey.correctOptionId,
      );
      await _tapVisibleText(tester, wrongChoice.label);
      await _tapVisibleText(tester, 'ដាក់ចម្លើយ');
      expect(find.text('មិនត្រឹមត្រូវទេ។ សូមសាកម្ដងទៀត។'), findsOneWidget);
      expect(find.text('នៅសល់ ៣/៤'), findsOneWidget);
      expect(harness.unlockedGateIds.contains('G1'), isFalse);
      _expectKhmerOnlyVisibleText();

      // Dismiss without solving -> gate stays locked and re-entry retries cleanly.
      final closeBtn = find.byTooltip('បិទ');
      await tester.ensureVisible(closeBtn);
      await tester.tap(closeBtn);
      await _settleUi(tester);
      expect(await g1Future, isFalse);
      expect(harness.unlockedGateIds, isEmpty);

      final g1RetryFuture = harness.visitGate('G1');
      await _settleUi(tester);
      final g1RetryPuzzle = tester
          .widget<PictureMatchingWidget>(find.byType(PictureMatchingWidget))
          .puzzle!;
      await _tapVisibleText(tester, g1RetryPuzzle.targetVocabulary.khmerWord);
      await _tapVisibleText(tester, 'ដាក់ចម្លើយ');
      expect(find.text('ត្រឹមត្រូវ!'), findsOneWidget);
      expect(find.text('ម្ចាស់ពាក្យ'), findsOneWidget);
      _expectKhmerOnlyVisibleText();
      await _tapVisibleText(tester, 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង');
      expect(await g1RetryFuture, isTrue);
      expect(harness.clearedGates.value, 1);

      // Gate 2: Word Matching (easy, Khmer definitions, food pairs)
      final g2Future = harness.visitGate('G2');
      await _settleUi(tester);
      expect(find.byType(WordMatchingWidget), findsOneWidget);
      expect(find.text('ផ្គូផ្គងពាក្យ'), findsOneWidget);
      expect(find.text('ងាយ'), findsOneWidget);
      _expectKhmerOnlyVisibleText();

      final g2Puzzle = tester
          .widget<WordMatchingWidget>(find.byType(WordMatchingWidget))
          .puzzle!;
      expect(g2Puzzle.difficulty, PuzzleDifficulty.easy);
      for (final opt in g2Puzzle.prompt.options) {
        final item = g2Puzzle.answerKey.itemsByOptionId[opt.id]!;
        expect(item.difficulty, PuzzleDifficulty.easy);
        expect(seenVocabIds.add(item.id), isTrue);
      }

      // Wrong pair -> shows Khmer retry feedback and allows retry
      final firstEntry = g2Puzzle.answerKey.expectedPairs.entries.first;
      final wrongRight = g2Puzzle.prompt.rightOptions.firstWhere(
        (r) => r.id != firstEntry.value,
      );
      final leftWord = g2Puzzle.prompt.options.firstWhere(
        (o) => o.id == firstEntry.key,
      );
      await _tapVisibleText(tester, leftWord.label);
      await _tapVisibleText(tester, wrongRight.label);
      expect(find.text('មិនត្រឹមត្រូវទេ។ សូមសាកម្ដងទៀត។'), findsOneWidget);
      expect(find.text('នៅសល់ ៣/៤'), findsOneWidget);
      expect(harness.unlockedGateIds.contains('G2'), isFalse);
      _expectKhmerOnlyVisibleText();

      // Match pairs in reverse order to prove any completion order unlocks G2
      for (final entry
          in g2Puzzle.answerKey.expectedPairs.entries.toList().reversed) {
        final wordLabel = g2Puzzle.prompt.options
            .singleWhere((o) => o.id == entry.key)
            .label;
        final defLabel = g2Puzzle.prompt.rightOptions
            .singleWhere((o) => o.id == entry.value)
            .label;
        await _tapVisibleText(tester, wordLabel);
        await _tapVisibleText(tester, defLabel);
      }
      expect(find.text('គូដែលបានផ្គូផ្គង: ៣/៣'), findsOneWidget);
      _expectKhmerOnlyVisibleText();
      await _tapVisibleText(tester, 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង');
      expect(await g2Future, isTrue);
      expect(harness.clearedGates.value, 2);

      // Gate 3: Short Word Building (easy, Khmer, ta)
      final g3Future = harness.visitGate('G3');
      await _settleUi(tester);
      expect(find.byType(SyllableOrderingWidget), findsOneWidget);
      expect(find.text('បង្កើតពាក្យខ្លី'), findsOneWidget);
      expect(find.text('ងាយ'), findsOneWidget);
      _expectKhmerOnlyVisibleText();

      final g3Puzzle = tester
          .widget<SyllableOrderingWidget>(find.byType(SyllableOrderingWidget))
          .puzzle!;
      expect(g3Puzzle.difficulty, PuzzleDifficulty.easy);
      expect(g3Puzzle.targetVocabulary.difficulty, PuzzleDifficulty.easy);
      expect(seenVocabIds.add(g3Puzzle.targetVocabulary.id), isTrue);

      // Tap wrong tile order/combination -> feedback + Reset/Retry
      final chips = g3Puzzle.prompt.syllableChips;
      final expectedTiles = g3Puzzle.answerKey.expectedSyllables;
      final distractor = chips.firstWhere((c) => !expectedTiles.contains(c));
      await _tapVisibleText(tester, expectedTiles.first);
      await _tapVisibleText(tester, distractor);
      await _tapVisibleText(tester, 'ពិនិត្យចម្លើយ');
      expect(find.text('មិនត្រឹមត្រូវទេ។ សូមសាកម្ដងទៀត។'), findsOneWidget);
      expect(find.text('នៅសល់ ៣/៤'), findsOneWidget);
      expect(harness.unlockedGateIds.contains('G3'), isFalse);
      _expectKhmerOnlyVisibleText();

      await _tapVisibleText(tester, 'រៀបឡើងវិញ');
      for (final tile in expectedTiles) {
        await _tapVisibleText(tester, tile);
      }
      await _tapVisibleText(tester, 'ពិនិត្យចម្លើយ');
      expect(find.text('ត្រឹមត្រូវ!'), findsOneWidget);
      _expectKhmerOnlyVisibleText();
      await _tapVisibleText(tester, 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង');
      expect(await g3Future, isTrue);
      expect(harness.clearedGates.value, 3);
      expect(harness.totalScore.value, greaterThan(0));

      // Reaching the goal unlocks Victory once all three gates pass.
      harness.reachElephantIfUnlocked();
      await _settleUi(tester);
      expect(find.byType(LevelResultDialog), findsOneWidget);
      expect(find.text('ជ័យជម្នះ'), findsOneWidget);
    },
  );

  test(
    'PuzzleIntegrationAdapter avoids repeating previously used Level 1 words when excluded',
    () async {
      final adapter = PuzzleIntegrationAdapter(
        repository: repository,
        generator: PuzzleGenerator(repository: repository, random: Random(7)),
      );
      const service = PuzzleDifficultyService();
      final seen = <String>{};
      for (var i = 0; i < 4; i++) {
        final outcome = await adapter.loadPuzzleForLevel(
          levelId: firstLevelId,
          puzzleType: PuzzleType.pictureMatching,
          useKhmerDefinitions: true,
          excludeVocabularyIds: seen,
        );
        expect(outcome.isSuccess, isTrue);
        final id = outcome.puzzle!.targetVocabulary.id;
        expect(seen.add(id), isTrue, reason: 'Repeated target $id at round $i');
      }
      expect(service.getAssignedQuestionsForLevel(firstLevelId), hasLength(3));
    },
  );
}
