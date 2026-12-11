import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';

class _SyllableBundle extends CachingAssetBundle {
  _SyllableBundle(this._payload);

  final String _payload;

  @override
  Future<ByteData> load(String key) async => ByteData(0);

  @override
  Future<String> loadString(String key, {bool cache = true}) async => _payload;
}

void main() {
  final sampleJson = jsonEncode([
    {
      'id': 'elephant',
      'khmerWord': 'ដំរី',
      'syllables': ['ដំ', 'រី'],
      'definition_km': 'សត្វធំមួយប្រភេទ ដែលមានប្រមោយវែង។',
      'englishMeaning': 'Elephant',
      'category': 'animals',
      'difficulty': 'easy',
      'imagePath': 'assets/images/vocabulary/elephant.png',
      'hints': {
        'easy': 'A gentle giant in Angkor.',
        'medium': 'Starts with ដំ.',
        'strong': 'Combine ដំ followed by រី.',
      },
      'educationalNote': 'ដំរី combines ដំ + រី.',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
      },
    },
    {
      'id': 'banana',
      'khmerWord': 'ចេក',
      'syllables': ['ចេក'],
      'definition_km': 'ផ្លែឈើមានសម្បកពណ៌លឿង។',
      'englishMeaning': 'Banana',
      'category': 'food',
      'difficulty': 'easy',
      'imagePath': 'assets/images/vocabulary/banana.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
      },
    },
    {
      'id': 'water',
      'khmerWord': 'ទឹក',
      'syllables': ['ទឹក'],
      'definition_km': 'វត្ថុរាវសម្រាប់ផឹក។',
      'englishMeaning': 'Water',
      'category': 'food',
      'difficulty': 'easy',
      'imagePath': 'assets/images/vocabulary/water.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
      },
    },
    {
      'id': 'flower',
      'khmerWord': 'ផ្កា',
      'syllables': ['ផ្កា'],
      'definition_km': 'ផ្នែករបស់រុក្ខជាតិ។',
      'englishMeaning': 'Flower',
      'category': 'nature',
      'difficulty': 'easy',
      'imagePath': 'assets/images/vocabulary/flower.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
      },
    },
    {
      'id': 'hand',
      'khmerWord': 'ដៃ',
      'syllables': ['ដៃ'],
      'formationTiles': ['ដ', 'ៃ'],
      'distractorTiles': ['ា', 'ូ'],
      'definition_km': 'អវយវៈរបស់មនុស្ស សម្រាប់កាន់។',
      'englishMeaning': 'Hand',
      'category': 'daily_life',
      'difficulty': 'easy',
      'imagePath': 'assets/images/vocabulary/hand.png',
      'verification': {
        'spelling': 'verified',
        'meaning': 'verified',
        'syllables': 'verified',
      },
    },
  ]);

  KhmerPuzzleRepository createRepo() => KhmerPuzzleRepository(
    loader: KhmerVocabularyLoader(assetBundle: _SyllableBundle(sampleJson)),
  );

  PuzzleIntegrationAdapter createAdapter() => PuzzleIntegrationAdapter(
    repository: createRepo(),
    generator: PuzzleGenerator(repository: createRepo(), random: Random(1)),
  );

  group('T73 — SyllableOrderingScreen integration', () {
    testWidgets('fromRequest loads puzzle, resets, solves and emits event', (
      tester,
    ) async {
      const request = PuzzleRequest(
        levelId: 'level_03_stele',
        puzzleType: PuzzleType.syllableOrdering,
        difficulty: PuzzleDifficulty.easy,
        category: 'animals',
        configuration: PuzzleRequestConfig(
          targetVocabularyId: 'elephant',
          requireVerifiedSyllables: true,
        ),
      );

      final events = <PuzzleCompletionEvent>[];
      final screen = SyllableOrderingScreen.fromRequest(
        request: request,
        repository: createRepo(),
        adapter: createAdapter(),
        onCompletionEvent: events.add,
      );
      expect(screen.effectiveRequest.puzzleType, PuzzleType.syllableOrdering);
      expect(screen.effectiveRequest.levelId, 'level_03_stele');

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: screen,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Syllable Ordering'), findsOneWidget);
      expect(find.text('Elephant'), findsOneWidget);

      // Tap first tile, then reset, then place expected order ដំ -> រី.
      await tester.tap(find.text('រី').first);
      await tester.pump();
      await tester.ensureVisible(find.text('Reset'));
      await tester.tap(find.text('Reset'));
      await tester.pump();

      await tester.tap(find.text('ដំ').first);
      await tester.pump();
      await tester.tap(find.text('រី').first);
      await tester.pump();

      await tester.ensureVisible(find.text('Check Answer'));
      await tester.tap(find.text('Check Answer'));
      await tester.pump();

      expect(events, hasLength(1));
      expect(events.single.levelId, 'level_03_stele');
      expect(events.single.puzzleType, PuzzleType.syllableOrdering);
      expect(events.single.isPassed, isTrue);
      expect(events.single.score, greaterThan(0));
    });

    testWidgets('showAsOverlay returns completion event when closed', (
      tester,
    ) async {
      const request = PuzzleRequest(
        levelId: 'level_03_overlay',
        puzzleType: PuzzleType.syllableOrdering,
        difficulty: PuzzleDifficulty.easy,
        category: 'animals',
        configuration: PuzzleRequestConfig(targetVocabularyId: 'elephant'),
      );

      PuzzleCompletionEvent? returnedEvent;

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    returnedEvent = await SyllableOrderingScreen.showAsOverlay(
                      context,
                      request: request,
                      repository: createRepo(),
                      adapter: createAdapter(),
                    );
                  },
                  child: const Text('Launch Syllable Overlay'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Syllable Overlay'));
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

      expect(returnedEvent, isNotNull);
      expect(returnedEvent!.isPassed, isTrue);
      expect(returnedEvent!.levelId, 'level_03_overlay');
    });

    testWidgets('emits failed event once when max attempts are exhausted', (
      tester,
    ) async {
      const request = PuzzleRequest(
        levelId: 'level_03_fail',
        puzzleType: PuzzleType.syllableOrdering,
        difficulty: PuzzleDifficulty.easy,
        category: 'animals',
        configuration: PuzzleRequestConfig(targetVocabularyId: 'elephant'),
      );

      final events = <PuzzleCompletionEvent>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: AngkorPuzzleTheme.storybookThemeData(),
          home: SyllableOrderingScreen.fromRequest(
            request: request,
            repository: createRepo(),
            adapter: createAdapter(),
            onCompletionEvent: events.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Wrong order រី -> ដំ.
      await tester.tap(find.text('រី').first);
      await tester.pump();
      await tester.tap(find.text('ដំ').first);
      await tester.pump();

      for (var i = 0; i < 4; i++) {
        await tester.ensureVisible(find.text('Check Answer'));
        await tester.tap(find.text('Check Answer'));
        await tester.pump();
      }

      expect(events, hasLength(1));
      expect(events.single.isFailed, isTrue);
      expect(events.single.score, isNull);
    });

    testWidgets('example host opens syllable and short word overlays', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1024, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: PuzzleIntegrationExampleScreen(
            repository: createRepo(),
            adapter: createAdapter(),
            useDialogMode: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Launch Angkor Stele (Syllables) overlay.
      await tester.tap(find.text('Angkor Stele (Syllables)'));
      await tester.pumpAndSettle();
      expect(find.byType(SyllableOrderingWidget), findsOneWidget);

      await tester.tap(find.text('ដំ').first);
      await tester.pump();
      await tester.tap(find.text('រី').first);
      await tester.pump();
      await tester.ensureVisible(find.text('Check Answer'));
      await tester.tap(find.text('Check Answer'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.text('Checkpoint Unlocked!'), findsOneWidget);

      // Launch Village Trail (Short Word) overlay.
      await tester.ensureVisible(find.text('Village Trail (Short Word)'));
      await tester.tap(find.text('Village Trail (Short Word)'));
      await tester.pumpAndSettle();
      expect(find.text('Build Short Word'), findsOneWidget);
      expect(find.text('Hand'), findsOneWidget);
    });
  });
}
