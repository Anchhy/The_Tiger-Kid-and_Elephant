import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';

void main() {
  const tiger = VocabularyItem(
    id: 'tiger',
    khmerWord: 'ខ្លា',
    syllables: ['ខ្លា'],
    formationTiles: ['ខ្ល', 'ា'],
    distractorTiles: ['ី', 'ោ'],
    definitionKm: 'សត្វព្រៃមានឆ្នូតខ្មៅ។',
    englishMeaning: 'Tiger',
    category: 'animals',
    difficulty: PuzzleDifficulty.easy,
    imagePath: 'assets/images/vocabulary/tiger.png',
    hints: VocabularyHints(
      easy: 'A striped wild cat in the jungle.',
      medium: 'Starts with consonant ខ and subscript ្ល.',
      strong: 'Combine ខ្ល with vowel ា.',
    ),
    educationalNote: 'ខ្លា means tiger.',
    exampleKm: 'ខ្លារស់នៅក្នុងព្រៃធំ។',
    verification: VocabularyVerification(
      spelling: VerificationStatus.verified,
      meaning: VerificationStatus.verified,
      syllables: VerificationStatus.verified,
    ),
  );

  const cow = VocabularyItem(
    id: 'cow',
    khmerWord: 'គោ',
    syllables: ['គោ'],
    definitionKm: 'សត្វចិញ្ចឹមក្នុងភូមិ។',
    englishMeaning: 'Cow',
    category: 'animals',
    difficulty: PuzzleDifficulty.easy,
    imagePath: 'assets/images/vocabulary/cow.png',
    verification: VocabularyVerification(
      spelling: VerificationStatus.verified,
      meaning: VerificationStatus.verified,
      syllables: VerificationStatus.verified,
    ),
  );

  const water = VocabularyItem(
    id: 'water',
    khmerWord: 'ទឹក',
    syllables: ['ទឹក'],
    definitionKm: 'វត្ថុរាវសម្រាប់ផឹក។',
    englishMeaning: 'Water',
    category: 'food',
    difficulty: PuzzleDifficulty.easy,
    imagePath: 'assets/images/vocabulary/water.png',
    verification: VocabularyVerification(
      spelling: VerificationStatus.verified,
      meaning: VerificationStatus.verified,
      syllables: VerificationStatus.verified,
    ),
  );

  const hand = VocabularyItem(
    id: 'hand',
    khmerWord: 'ដៃ',
    syllables: ['ដៃ'],
    formationTiles: ['ដ', 'ៃ'],
    distractorTiles: ['ា', 'ូ'],
    definitionKm: 'អវយវៈសម្រាប់កាន់។',
    englishMeaning: 'Hand',
    category: 'daily_life',
    difficulty: PuzzleDifficulty.easy,
    imagePath: 'assets/images/vocabulary/hand.png',
    hints: VocabularyHints(
      easy: 'Used to hold and wave.',
      medium: 'Starts with consonant ដ.',
      strong: 'Pair ដ with vowel ៃ.',
    ),
    educationalNote: 'ដៃ means hand.',
    exampleKm: 'លាងដៃមុនញ៉ាំ។',
    verification: VocabularyVerification(
      spelling: VerificationStatus.verified,
      meaning: VerificationStatus.verified,
      syllables: VerificationStatus.verified,
    ),
  );

  group('T74 — Puzzle attempts & hint feedback UI', () {
    testWidgets(
      'PuzzleProgress renders heart pips reflecting remaining tries',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AngkorPuzzleTheme.storybookThemeData(),
            home: const Scaffold(
              body: PuzzleProgress(
                attemptsUsed: 1,
                maxAttempts: 4,
                completedSteps: 1,
                totalSteps: 3,
              ),
            ),
          ),
        );

        final hearts = find.byKey(const Key('puzzle_attempt_hearts'));
        expect(hearts, findsOneWidget);
        expect(
          find.descendant(of: hearts, matching: find.byIcon(Icons.favorite)),
          findsNWidgets(3),
        );
        expect(
          find.descendant(
            of: hearts,
            matching: find.byIcon(Icons.favorite_border),
          ),
          findsOneWidget,
        );
        expect(find.text('Attempts left: 3/4'), findsOneWidget);
      },
    );

    testWidgets('PuzzleFeedbackBanner renders EN and KM states cleanly', (
      tester,
    ) async {
      const wrongResult = PuzzleResult(
        puzzleId: 'p1',
        puzzleType: PuzzleType.shortWordBuilding,
        difficulty: PuzzleDifficulty.easy,
        vocabularyId: 'hand',
        isSolved: false,
        attempts: 1,
        hintsUsed: 0,
        feedbackMessage: 'Almost! Check the vowel sound.',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  PuzzleFeedbackBanner.forAnswer(
                    context: context,
                    result: wrongResult,
                    finished: false,
                    remainingAttempts: 3,
                    maxAttempts: 4,
                  ),
                  PuzzleFeedbackBanner.forAnswer(
                    context: context,
                    result: wrongResult,
                    finished: true,
                    remainingAttempts: 0,
                    maxAttempts: 4,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
      expect(find.text('3/4 left'), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      expect(find.text('0/4 left'), findsOneWidget);
      expect(
        find.text('Nice effort! Try again with a fresh word.'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: khmerLocale,
          supportedLocales: const [khmerLocale],
          localizationsDelegates: khmerLocalizationDelegates,
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Builder(
            builder: (context) => Scaffold(
              body: PuzzleFeedbackBanner.forAnswer(
                context: context,
                result: const PuzzleResult(
                  puzzleId: 'p1',
                  puzzleType: PuzzleType.wordMatching,
                  difficulty: PuzzleDifficulty.easy,
                  vocabularyId: 'tiger',
                  isSolved: true,
                  attempts: 1,
                  hintsUsed: 0,
                  feedbackMessage: 'Solved!',
                ),
                finished: true,
                exampleKm: 'ខ្លារស់នៅក្នុងព្រៃធំ។',
              ),
            ),
          ),
        ),
      );

      expect(find.text('ត្រឹមត្រូវ!'), findsOneWidget);
      expect(find.text('បានដោះស្រាយ'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    });

    testWidgets('Hint flow decrements Lantern Hints across Picture Matching', (
      tester,
    ) async {
      final puzzle = PictureMatchingGenerator(random: Random(3)).generate(
        vocabularyPool: const [tiger, cow, water],
        difficulty: PuzzleDifficulty.easy,
        targetVocabularyId: 'tiger',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Scaffold(body: PictureMatchingWidget(puzzle: puzzle)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hint (3/3)'));
      await tester.pump();
      expect(find.text('Lantern Hint 1/3'), findsOneWidget);
      expect(find.text('Hint (2/3)'), findsOneWidget);

      await tester.tap(find.text('Hint (2/3)'));
      await tester.pump();
      expect(find.text('Lantern Hint 2/3'), findsOneWidget);
      expect(find.text('Hint (1/3)'), findsOneWidget);

      await tester.tap(find.text('Hint (1/3)'));
      await tester.pump();
      expect(find.text('Lantern Hint 3/3'), findsOneWidget);
      expect(find.text('Hint (0/3)'), findsOneWidget);

      final wrongOption = puzzle.prompt.options.firstWhere(
        (o) => o.id != puzzle.answerKey.correctOptionId,
      );
      await tester.tap(find.text(wrongOption.label));
      await tester.pump();
      await tester.ensureVisible(find.text('Submit Answer'));
      await tester.tap(find.text('Submit Answer'));
      await tester.pump();

      expect(find.text('Attempts left: 3/4'), findsOneWidget);
      expect(find.text('3/4 left'), findsOneWidget);
      expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
    });

    testWidgets('ShortWordBuilding shows image, slots, and no 320px overflow', (
      tester,
    ) async {
      final puzzle = ShortWordBuildingGenerator(random: Random(2)).generate(
        vocabularyPool: const [hand, tiger],
        difficulty: PuzzleDifficulty.easy,
        targetVocabularyId: 'hand',
      );

      for (final size in const [Size(320, 640), Size(844, 390)]) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AngkorPuzzleTheme.storybookThemeData(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
            home: Scaffold(
              body: SyllableOrderingWidget(
                key: ValueKey(size),
                puzzle: puzzle,
                imageBuilder: (context, path) =>
                    Container(key: Key('short_img_${size.width}'), height: 96),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(Key('short_img_${size.width}')), findsOneWidget);
        expect(find.byKey(const Key('puzzle_attempt_hearts')), findsOneWidget);

        // Place only the first tile to verify removable chip + '?' empty slot.
        await tester.ensureVisible(find.text('ដ').first);
        await tester.tap(find.text('ដ').first);
        await tester.pump();

        expect(find.byKey(const Key('empty_slot_1')), findsOneWidget);
        expect(find.byIcon(Icons.close), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
