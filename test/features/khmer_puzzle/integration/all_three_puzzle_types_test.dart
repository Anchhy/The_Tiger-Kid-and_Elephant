import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';

class _RepoFileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();
}

void main() {
  KhmerPuzzleRepository createRealRepo() => KhmerPuzzleRepository(
    loader: KhmerVocabularyLoader(assetBundle: _RepoFileBundle()),
  );

  PuzzleIntegrationAdapter createRealAdapter() =>
      PuzzleIntegrationAdapter(repository: createRealRepo());

  Widget stubImageBuilder(BuildContext context, String path) =>
      SizedBox(key: ValueKey('img_$path'), width: 96, height: 96);

  group('T75 — Bundled dataset contract across all puzzle types', () {
    test('loads all 3 core types and shortWordBuilding across tiers', () async {
      final adapter = createRealAdapter();

      for (final type in PuzzleType.values) {
        for (final difficulty in PuzzleDifficulty.values) {
          final outcome = await adapter.loadPuzzle(
            PuzzleRequest(
              levelId: 'contract_${type.name}_${difficulty.name}',
              puzzleType: type,
              difficulty: difficulty,
            ),
          );
          expect(
            outcome.isSuccess,
            isTrue,
            reason: '${type.name} ${difficulty.name}: ${outcome.error}',
          );

          final puzzle = outcome.puzzle!;
          expect(
            KhmerTextUtils.containsKhmer(puzzle.targetVocabulary.khmerWord),
            isTrue,
          );
          switch (type) {
            case PuzzleType.pictureMatching:
              expect(puzzle.answerKey.correctOptionId, isNotEmpty);
            case PuzzleType.wordMatching:
              expect(puzzle.answerKey.expectedPairs, isNotEmpty);
            case PuzzleType.syllableOrdering:
            case PuzzleType.shortWordBuilding:
              expect(
                KhmerTextUtils.containsKhmer(
                  puzzle.answerKey.expectedKhmerWord,
                ),
                isTrue,
              );
              expect(puzzle.answerKey.expectedSyllables, isNotEmpty);
          }
          expect(puzzle.prompt.maxAttempts, greaterThan(0));
          expect(puzzle.prompt.maxHints, greaterThan(0));
        }
      }

      for (final levelId in const [
        'level_01',
        'level_02',
        'level_03',
        'level_04',
        'level_05',
      ]) {
        final outcome = await adapter.loadPuzzleForLevel(
          levelId: levelId,
          puzzleType: PuzzleType.syllableOrdering,
        );
        expect(outcome.isSuccess, isTrue, reason: 'Failed for $levelId');
      }
    });
  });

  group('T75 — End-to-end UI flows for all three Khmer puzzle types', () {
    testWidgets('PictureMatchingScreen solves via overlay with hint + retry', (
      tester,
    ) async {
      PuzzleCompletionEvent? event;

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    event = await PictureMatchingScreen.showAsOverlay(
                      context,
                      request: const PuzzleRequest(
                        levelId: 't75_picture',
                        puzzleType: PuzzleType.pictureMatching,
                        difficulty: PuzzleDifficulty.easy,
                        category: 'animals',
                        configuration: PuzzleRequestConfig(
                          targetVocabularyId: 'tiger',
                        ),
                      ),
                      repository: createRealRepo(),
                      adapter: createRealAdapter(),
                      imageBuilder: stubImageBuilder,
                    );
                  },
                  child: const Text('Start Picture'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Start Picture'));
      await tester.pumpAndSettle();

      final widget = tester.widget<PictureMatchingWidget>(
        find.byType(PictureMatchingWidget),
      );
      final puzzle = widget.puzzle!;

      await tester.tap(find.text('Hint (3/3)'));
      await tester.pump();
      expect(find.text('Lantern Hint 1/3'), findsOneWidget);

      final wrongOption = puzzle.prompt.options.firstWhere(
        (o) => o.id != puzzle.answerKey.correctOptionId,
      );
      await tester.tap(find.text(wrongOption.label));
      await tester.pump();
      await tester.ensureVisible(find.text('Submit Answer'));
      await tester.tap(find.text('Submit Answer'));
      await tester.pump();
      expect(find.text('Attempts left: 3/4'), findsOneWidget);

      final correctOption = puzzle.prompt.options.firstWhere(
        (o) => o.id == puzzle.answerKey.correctOptionId,
      );
      await tester.tap(find.text(correctOption.label));
      await tester.pump();
      await tester.ensureVisible(find.text('Submit Answer'));
      await tester.tap(find.text('Submit Answer'));
      await tester.pump();

      await tester.ensureVisible(find.byTooltip('Close'));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.isPassed, isTrue);
      expect(event!.attempts, 2);
      expect(event!.hintsUsed, 1);
      expect(event!.score, greaterThan(0));
    });

    testWidgets('WordMatchingScreen solves all pairs cleanly via overlay', (
      tester,
    ) async {
      PuzzleCompletionEvent? event;

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    event = await WordMatchingScreen.showAsOverlay(
                      context,
                      request: const PuzzleRequest(
                        levelId: 't75_words',
                        puzzleType: PuzzleType.wordMatching,
                        difficulty: PuzzleDifficulty.easy,
                        category: 'family',
                      ),
                      repository: createRealRepo(),
                      adapter: createRealAdapter(),
                    );
                  },
                  child: const Text('Start Words'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Start Words'));
      await tester.pumpAndSettle();

      final puzzle = tester
          .widget<WordMatchingWidget>(find.byType(WordMatchingWidget))
          .puzzle!;

      for (final entry in puzzle.answerKey.expectedPairs.entries) {
        final left = puzzle.prompt.options
            .singleWhere((o) => o.id == entry.key)
            .label;
        final right = puzzle.prompt.rightOptions
            .singleWhere((o) => o.id == entry.value)
            .label;
        await tester.ensureVisible(find.text(left));
        await tester.tap(find.text(left));
        await tester.pump();
        await tester.ensureVisible(find.text(right));
        await tester.tap(find.text(right));
        await tester.pump();
      }

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.isPassed, isTrue);
      expect(event!.score, greaterThan(0));
    });

    testWidgets('SyllableOrderingScreen solves elephant cleanly via overlay', (
      tester,
    ) async {
      PuzzleCompletionEvent? event;

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    event = await SyllableOrderingScreen.showAsOverlay(
                      context,
                      request: const PuzzleRequest(
                        levelId: 't75_syllables',
                        puzzleType: PuzzleType.syllableOrdering,
                        difficulty: PuzzleDifficulty.easy,
                        configuration: PuzzleRequestConfig(
                          targetVocabularyId: 'elephant',
                        ),
                      ),
                      repository: createRealRepo(),
                      adapter: createRealAdapter(),
                    );
                  },
                  child: const Text('Start Syllables'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Start Syllables'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ដំ').first);
      await tester.pump();
      await tester.tap(find.text('រី').first);
      await tester.pump();
      await tester.ensureVisible(find.text('Check Answer'));
      await tester.tap(find.text('Check Answer'));
      await tester.pump();

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.isPassed, isTrue);
      expect(event!.puzzleType, PuzzleType.syllableOrdering);
      expect(event!.score, greaterThan(0));
    });

    testWidgets('ShortWordBuildingScreen solves hand in 844x390 landscape', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(844, 390));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      PuzzleCompletionEvent? event;

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    event = await ShortWordBuildingScreen.showAsOverlay(
                      context,
                      request: const PuzzleRequest(
                        levelId: 't75_short_word',
                        puzzleType: PuzzleType.shortWordBuilding,
                        difficulty: PuzzleDifficulty.easy,
                        configuration: PuzzleRequestConfig(
                          targetVocabularyId: 'hand',
                        ),
                      ),
                      repository: createRealRepo(),
                      adapter: createRealAdapter(),
                      imageBuilder: stubImageBuilder,
                    );
                  },
                  child: const Text('Start Short Word'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Start Short Word'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('ដ').first);
      await tester.tap(find.text('ដ').first);
      await tester.pump();
      expect(find.byKey(const Key('empty_slot_1')), findsOneWidget);

      await tester.ensureVisible(find.text('ៃ').first);
      await tester.tap(find.text('ៃ').first);
      await tester.pump();
      expect(find.text('ដៃ'), findsOneWidget);

      await tester.ensureVisible(find.text('Check Answer'));
      await tester.tap(find.text('Check Answer'));
      await tester.pump();
      await tester.ensureVisible(find.byTooltip('Close'));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(event, isNotNull);
      expect(event!.isPassed, isTrue);
      expect(event!.score, greaterThan(0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Khmer locale renders all 3 puzzle modes without overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(844, 390));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final entry in const [
        (PuzzleType.pictureMatching, 'ផ្គូផ្គងរូបភាព'),
        (PuzzleType.wordMatching, 'ផ្គូផ្គងពាក្យ'),
        (PuzzleType.syllableOrdering, 'រៀបព្យាង្គ'),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            locale: khmerLocale,
            supportedLocales: const [khmerLocale],
            localizationsDelegates: khmerLocalizationDelegates,
            theme: AngkorPuzzleTheme.storybookThemeData(),
            home: KhmerPuzzleScreen(
              key: ValueKey(entry.$1),
              levelId: 'level_01',
              puzzleType: entry.$1,
              difficulty: PuzzleDifficulty.easy,
              repository: createRealRepo(),
              adapter: createRealAdapter(),
              imageBuilder: stubImageBuilder,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(entry.$2), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
