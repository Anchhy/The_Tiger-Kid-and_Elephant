import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/services/game_audio.dart';

import '../../../services/recording_effects.dart';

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
      'category': 'food',
      'difficulty': 'easy',
      'image': 'assets/images/vocabulary/water.png',
      'hints': {
        'easy': 'A clear drink every day.',
        'medium': 'Found in rivers and rain.',
        'strong': 'Starts with ទ.',
      },
      'educationalNote': 'ទឹក (teuk) means water.',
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
      'hints': {
        'easy': 'A daily Cambodian meal.',
        'medium': 'Eaten warm from a bowl.',
        'strong': 'Starts with ប.',
      },
      'educationalNote': 'បាយ (baay) means cooked rice.',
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
      'hints': {
        'easy': 'A sweet dessert for celebrations.',
        'medium': 'Baked with two Khmer syllables.',
        'strong': 'First syllable is នំ.',
      },
      'educationalNote': 'នំខេក (num kheek) means cake.',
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
    KhmerPuzzleRepository repo,
  ) {
    return PuzzleIntegrationAdapter(
      repository: repo,
      generator: PuzzleGenerator(repository: repo, random: Random(7)),
    );
  }

  Future<void> tapMatchingOption(WidgetTester tester, String label) async {
    final finder = find.text(label);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  group('T57 — WordMatchingScreen integration', () {
    testWidgets(
      'WordMatchingScreen.fromRequest forwards onAnswerFeedback, onHintRequested, onPairMatched, and completion event',
      (tester) async {
        final repo = createRepository();
        final adapter = createDeterministicAdapter(repo);
        const request = PuzzleRequest(
          levelId: 'level_02',
          puzzleType: PuzzleType.wordMatching,
          difficulty: PuzzleDifficulty.easy,
          category: 'food',
        );

        final feedbackResults = <PuzzleResult>[];
        final matchedPairs = <PuzzleResult>[];
        final hints = <HintResponse>[];
        final completionEvents = <PuzzleCompletionEvent>[];

        final effects = RecordingEffects();
        final audio = effects.open();
        addTearDown(audio.dispose);
        await tester.pumpWidget(
          AudioScope(
            audio: audio,
            child: MaterialApp(
              theme: AngkorPuzzleTheme.storybookThemeData(),
              home: WordMatchingScreen.fromRequest(
                request: request,
                repository: repo,
                adapter: adapter,
                scoreCalculator: (result) => 85,
                onAnswerFeedback: feedbackResults.add,
                onPairMatched: matchedPairs.add,
                onHintRequested: hints.add,
                onCompletionEvent: completionEvents.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Word Matching'), findsOneWidget);

        final widget = tester.widget<WordMatchingWidget>(
          find.byType(WordMatchingWidget),
        );
        final leftOptions = widget.puzzle!.prompt.options;
        expect(leftOptions.length, 3);

        // Trigger one mismatch first to verify live feedback does not emit pair match or completion.
        final firstKhmer = leftOptions.first.label;
        final wrongEnglish = pairMeanings.values.firstWhere(
          (meaning) => meaning != pairMeanings[firstKhmer],
        );
        await tapMatchingOption(tester, firstKhmer);
        await tapMatchingOption(tester, wrongEnglish);

        expect(effects.played, [GameCue.incorrect]);
        expect(
          tester
              .widget<PuzzleFeedbackBanner>(find.byType(PuzzleFeedbackBanner))
              .isCorrect,
          isFalse,
        );
        expect(feedbackResults, hasLength(1));
        expect(feedbackResults.single.isSolved, isFalse);
        expect(matchedPairs, isEmpty);
        expect(completionEvents, isEmpty);

        // Request a progressive hint.
        await tester.ensureVisible(find.byType(HintButton));
        await tester.tap(find.byType(HintButton));
        await tester.pump();
        expect(hints, hasLength(1));
        expect(hints.single.hasHint, isTrue);

        // Solve all remaining pairs.
        for (final option in leftOptions) {
          await tapMatchingOption(tester, option.label);
          await tapMatchingOption(tester, pairMeanings[option.label]!);
        }

        expect(
          effects.played.where((cue) => cue == GameCue.correct),
          hasLength(3),
        );
        expect(matchedPairs, hasLength(leftOptions.length));
        expect(feedbackResults.where((r) => r.isSolved), hasLength(3));
        expect(completionEvents, hasLength(1));
        expect(completionEvents.single.levelId, 'level_02');
        expect(completionEvents.single.puzzleType, PuzzleType.wordMatching);
        expect(completionEvents.single.isCompleted, isTrue);
        expect(completionEvents.single.isCorrect, isTrue);
        expect(completionEvents.single.score, 85);
      },
    );

    testWidgets(
      'WordMatchingScreen.showAsOverlay renders cleanly across landscape sizes and returns PuzzleCompletionEvent on close',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final repo = createRepository();
        final adapter = createDeterministicAdapter(repo);
        const request = PuzzleRequest(
          levelId: 'level_02_word_overlay',
          puzzleType: PuzzleType.wordMatching,
          difficulty: PuzzleDifficulty.easy,
          category: 'food',
        );

        PuzzleCompletionEvent? returnedEvent;
        final matchedPairs = <PuzzleResult>[];

        await tester.binding.setSurfaceSize(const Size(844, 390));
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
                        onPairMatched: matchedPairs.add,
                      );
                    },
                    child: const Text('Open Word Matching Overlay'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Word Matching Overlay'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final size in const [Size(900, 540), Size(1024, 600)]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        final widget = tester.widget<WordMatchingWidget>(
          find.byType(WordMatchingWidget),
        );
        for (final option in widget.puzzle!.prompt.options) {
          await tapMatchingOption(tester, option.label);
          await tapMatchingOption(tester, pairMeanings[option.label]!);
        }

        expect(matchedPairs, hasLength(3));

        final closeButton = find.byTooltip('Close');
        await tester.ensureVisible(closeButton);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();

        expect(returnedEvent, isNotNull);
        expect(returnedEvent!.levelId, 'level_02_word_overlay');
        expect(returnedEvent!.puzzleType, PuzzleType.wordMatching);
        expect(returnedEvent!.isCompleted, isTrue);
        expect(returnedEvent!.isCorrect, isTrue);
      },
    );

    testWidgets(
      'WordMatchingScreen emits failure completion event when max attempts are exhausted',
      (tester) async {
        final repo = createRepository();
        final adapter = createDeterministicAdapter(repo);
        const request = PuzzleRequest(
          levelId: 'level_02_retry',
          puzzleType: PuzzleType.wordMatching,
          difficulty: PuzzleDifficulty.easy,
          category: 'food',
        );

        final completionEvents = <PuzzleCompletionEvent>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: AngkorPuzzleTheme.storybookThemeData(),
            home: WordMatchingScreen.fromRequest(
              request: request,
              repository: repo,
              adapter: adapter,
              onCompletionEvent: completionEvents.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final widget = tester.widget<WordMatchingWidget>(
          find.byType(WordMatchingWidget),
        );
        final prompt = widget.puzzle!.prompt;
        final khmerLabel = prompt.options.first.label;
        final wrongEnglish = pairMeanings.values.firstWhere(
          (meaning) => meaning != pairMeanings[khmerLabel],
        );

        for (var i = 0; i < prompt.maxAttempts; i++) {
          await tapMatchingOption(tester, khmerLabel);
          await tapMatchingOption(tester, wrongEnglish);
        }

        expect(completionEvents, hasLength(1));
        expect(completionEvents.single.levelId, 'level_02_retry');
        expect(completionEvents.single.isCompleted, isTrue);
        expect(completionEvents.single.isCorrect, isFalse);
        expect(completionEvents.single.score, 0);
      },
    );

    testWidgets(
      'PuzzleIntegrationExampleScreen launches Tonle Sap Dock Word Matching overlay and logs Pair Matched feedback',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(1024, 600));

        final repo = createRepository();
        final adapter = createDeterministicAdapter(repo);

        await tester.pumpWidget(
          MaterialApp(
            home: PuzzleIntegrationExampleScreen(
              repository: repo,
              adapter: adapter,
              useDialogMode: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('Tonle Sap Dock (Words)'));
        await tester.tap(find.text('Tonle Sap Dock (Words)'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Word Matching'), findsOneWidget);

        final widget = tester.widget<WordMatchingWidget>(
          find.byType(WordMatchingWidget),
        );
        final firstKhmer = widget.puzzle!.prompt.options.first.label;
        await tapMatchingOption(tester, firstKhmer);
        await tapMatchingOption(tester, pairMeanings[firstKhmer]!);

        final closeButton = find.byTooltip('Close');
        await tester.ensureVisible(closeButton);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();

        expect(find.textContaining('Pair Matched'), findsOneWidget);
      },
    );
  });
}
