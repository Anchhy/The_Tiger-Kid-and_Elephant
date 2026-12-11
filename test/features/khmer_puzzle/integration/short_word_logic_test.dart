import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  KhmerPuzzleRepository createRealRepo() {
    const vocabPath = 'assets/data/khmer_vocabulary.json';
    final raw = File(vocabPath).readAsStringSync();
    return KhmerPuzzleRepository(
      loader: KhmerVocabularyLoader(assetBundle: _StringAssetBundle(raw)),
    );
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  group('Short Khmer Word Logic Redefinition', () {
    test('easy prefers 1-syllable words and medium stays short', () async {
      final repo = createRealRepo();
      final pool = await repo.getAllVocabulary();
      final wordGen = WordMatchingGenerator(random: Random(7));
      final picGen = PictureMatchingGenerator(random: Random(7));

      final easyWords = wordGen.generate(
        vocabularyPool: pool,
        difficulty: PuzzleDifficulty.easy,
      );
      final easyLeft = easyWords.answerKey.itemsByOptionId.values.where(
        (item) =>
            easyWords.prompt.options.any((o) => o.label == item.khmerWord),
      );
      expect(easyLeft.every((item) => item.isSingleSyllable), isTrue);

      final hardWords = wordGen.generate(
        vocabularyPool: pool,
        difficulty: PuzzleDifficulty.hard,
      );
      final hardLeft = hardWords.answerKey.itemsByOptionId.values.where(
        (item) =>
            hardWords.prompt.options.any((o) => o.label == item.khmerWord),
      );
      expect(hardLeft.every((item) => item.isShortWord), isTrue);

      final easyPic = picGen.generate(
        vocabularyPool: pool,
        difficulty: PuzzleDifficulty.easy,
      );
      expect(easyPic.targetVocabulary.isSingleSyllable, isTrue);
    });

    test('Level 1 gate words exist and build valid tile puzzles', () async {
      final repo = createRealRepo();
      final adapter = PuzzleIntegrationAdapter(
        repository: repo,
        generator: PuzzleGenerator(repository: repo, random: Random(7)),
      );
      const validator = PuzzleValidationService();

      const expectedGates = {
        'ta': ('តា', ['ត', 'ា']),
        'hand': ('ដៃ', ['ដ', 'ៃ']),
        'cow': ('គោ', ['គ', 'ោ']),
        'mother': ('ម៉ែ', ['ម៉', 'ែ']),
        'dad': ('ប៉ា', ['ប៉', 'ា']),
        'tree': ('ឈើ', ['ឈ', 'ើ']),
      };

      for (final entry in expectedGates.entries) {
        final req = PuzzleRequest(
          levelId: 'level_01',
          puzzleType: PuzzleType.shortWordBuilding,
          difficulty: PuzzleDifficulty.easy,
          configuration: PuzzleRequestConfig(targetVocabularyId: entry.key),
        );
        final load = await adapter.loadPuzzle(req);
        expect(load.isSuccess, isTrue, reason: 'Failed loading ${entry.key}');

        final puzzle = load.puzzle!;
        final (expectedWord, expectedTiles) = entry.value;
        expect(puzzle.targetVocabulary.khmerWord, expectedWord);
        expect(puzzle.prompt.expectedTileCount, expectedTiles.length);
        expect(puzzle.prompt.syllableChips.length, greaterThanOrEqualTo(4));

        final wrongDistractor = puzzle.prompt.syllableChips.firstWhere(
          (t) => !expectedTiles.contains(t),
        );
        final wrongOutcome = adapter.submitAnswer(
          request: req,
          puzzle: puzzle,
          selectedSyllables: [expectedTiles.first, wrongDistractor],
          attempts: 1,
        );
        expect(wrongOutcome.result?.isSolved, isFalse);
        expect(wrongOutcome.completionEvent, isNull);

        final passOutcome = adapter.submitAnswer(
          request: req,
          puzzle: puzzle,
          selectedSyllables: expectedTiles,
          attempts: 2,
        );
        expect(passOutcome.completionEvent?.isPassed, isTrue);
        expect(passOutcome.completionEvent?.score, 80);
      }

      final gatePuzzle = ShortWordBuildingGenerator.fromGateTiles(
        puzzleId: 'G2',
        formedWord: 'ដៃ',
        targetTiles: const ['ដ', 'ៃ'],
        distractorTiles: const ['ា', 'ូ'],
        englishMeaning: 'Hand',
        random: Random(7),
      );
      final gateResult = validator.validateSubmission(
        puzzle: gatePuzzle,
        selectedSyllables: const ['ដ', 'ៃ'],
      );
      expect(gateResult.isSolved, isTrue);
      expect(gateResult.feedbackMessage, contains('ដៃ'));
    });

    testWidgets('WordMatching hint skips already matched first pair', (
      tester,
    ) async {
      final repo = createRealRepo();
      final pool = await repo.getAllVocabulary();
      final puzzle = WordMatchingGenerator(
        random: Random(7),
      ).generate(vocabularyPool: pool, difficulty: PuzzleDifficulty.easy);

      final hints = <HintResponse>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Scaffold(
            body: WordMatchingWidget(
              puzzle: puzzle,
              onHintRequested: hints.add,
            ),
          ),
        ),
      );

      final firstLeft = puzzle.prompt.options.first;
      final firstItem = puzzle.answerKey.itemsByOptionId[firstLeft.id]!;
      await tapText(tester, firstItem.khmerWord);
      await tapText(tester, firstItem.englishMeaning);

      final secondLeft = puzzle.prompt.options[1];
      final secondItem = puzzle.answerKey.itemsByOptionId[secondLeft.id]!;

      await tester.ensureVisible(find.byType(HintButton));
      await tester.tap(find.byType(HintButton));
      await tester.pump();

      expect(hints, hasLength(1));
      expect(hints.single.hasHint, isTrue);
      expect(hints.single.hintsUsed, 1);
      expect(hints.single.text, startsWith('${secondItem.englishMeaning}:'));
    });

    testWidgets('KhmerPuzzleScreen emits positive default score on solve', (
      tester,
    ) async {
      final repo = createRealRepo();
      final adapter = PuzzleIntegrationAdapter(
        repository: repo,
        generator: PuzzleGenerator(repository: repo, random: Random(7)),
      );
      final events = <PuzzleCompletionEvent>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: KhmerPuzzleScreen.fromRequest(
            request: const PuzzleRequest(
              levelId: 'level_01',
              puzzleType: PuzzleType.shortWordBuilding,
              difficulty: PuzzleDifficulty.easy,
              configuration: PuzzleRequestConfig(targetVocabularyId: 'ta'),
            ),
            adapter: adapter,
            onCompletionEvent: events.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapText(tester, 'ត');
      await tapText(tester, 'ា');
      await tapText(tester, 'Check Answer');

      expect(events, hasLength(1));
      expect(events.single.isPassed, isTrue);
      expect(events.single.score, 100);
    });

    testWidgets('ShortWordBuildingScreen overlay returns passed event', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1024, 600));

      final repo = createRealRepo();
      final adapter = PuzzleIntegrationAdapter(
        repository: repo,
        generator: PuzzleGenerator(repository: repo, random: Random(7)),
      );
      PuzzleCompletionEvent? returnedEvent;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    final event = await ShortWordBuildingScreen.showAsOverlay(
                      context,
                      request: const PuzzleRequest(
                        levelId: 'level_01',
                        puzzleType: PuzzleType.shortWordBuilding,
                        difficulty: PuzzleDifficulty.easy,
                        configuration: PuzzleRequestConfig(
                          targetVocabularyId: 'ta',
                        ),
                      ),
                      repository: repo,
                      adapter: adapter,
                    );
                    returnedEvent = event;
                  },
                  child: const Text('Open Short Word Overlay'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Short Word Overlay'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Build Short Word'), findsOneWidget);

      await tapText(tester, 'ត');
      await tapText(tester, 'ា');
      expect(find.text('តា'), findsWidgets);

      await tapText(tester, 'Check Answer');
      final closeBtn = find.byTooltip('Close');
      await tester.ensureVisible(closeBtn);
      await tester.tap(closeBtn);
      await tester.pumpAndSettle();

      expect(returnedEvent, isNotNull);
      expect(returnedEvent!.puzzleType, PuzzleType.shortWordBuilding);
      expect(returnedEvent!.isPassed, isTrue);
      expect(returnedEvent!.score, 100);
    });
  });
}
