import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/maze_level_loader.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';

import '../../gameplay/maze_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const service = PuzzleDifficultyService();
  final repository = KhmerPuzzleRepository();
  final adapter = PuzzleIntegrationAdapter(repository: repository);
  const expected = <String, List<String?>>{
    'level_01': ['cow', null, 'ta'],
    'level_02': ['monkey', 'star', 'forest'],
    'level_03': ['mountain', 'flower', 'rain'],
    'level_04': ['bicycle', null, 'book'],
    'level_05': ['school', null, 'butterfly'],
  };

  setUpAll(() async {
    await repository.getAllVocabulary();
    final fonts = FontLoader('Noto Sans Khmer')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Bold.ttf'));
    await fonts.load();
  });

  test(
    'Village Trail configures diverse beginner G1-G3 modes matching maze gates',
    () async {
      final gates = villageTrailLevel.puzzleGates;
      final questions = service.getAssignedQuestionsForLevel(firstLevelId);
      expect(questions.map((q) => q.gateId), gates.map((g) => g.gateId));
      expect(questions.map((q) => q.puzzleType), [
        PuzzleType.pictureMatching,
        PuzzleType.wordMatching,
        PuzzleType.shortWordBuilding,
      ]);
      expect(questions.map((q) => q.category).toSet(), hasLength(3));
      expect(
        questions.every((q) => q.difficulty == PuzzleDifficulty.easy),
        isTrue,
      );
      final g1 = await repository.getByIdOrThrow(
        questions[0].targetVocabularyId!,
      );
      final g3 = await repository.getByIdOrThrow(
        questions[2].targetVocabularyId!,
      );
      expect(g1.isSingleSyllable, isTrue);
      expect(g1.hasImage, isTrue);
      expect(g3.isSingleSyllable, isTrue);
      expect(g3.supportsShortWordBuilding, isTrue);
    },
  );

  test(
    'Jungle Trail gates align with curated Level 3 Khmer puzzle assignments',
    () async {
      final jungle = testLevel(thirdLevelId);
      final gates = jungle.puzzleGates;
      final questions = service.getAssignedQuestionsForLevel(thirdLevelId);
      expect(questions.map((q) => q.gateId), gates.map((g) => g.gateId));
      final g1Item = await repository.getByIdOrThrow(
        questions.first.targetVocabularyId!,
      );
      expect(g1Item.khmerWord, gates.first.formedWord);
      expect(g1Item.formationTiles, gates.first.targetTiles);
    },
  );

  test(
    'Ancient Temple gates align with curated Level 4 Khmer puzzle assignments',
    () async {
      final temple = testLevel(fourthLevelId);
      final gates = temple.puzzleGates;
      final questions = service.getAssignedQuestionsForLevel(fourthLevelId);
      expect(questions.map((q) => q.gateId), gates.map((g) => g.gateId));
      final g1Item = await repository.getByIdOrThrow(
        questions.first.targetVocabularyId!,
      );
      expect(g1Item.khmerWord, gates.first.formedWord);
      final g3Item = await repository.getByIdOrThrow(
        questions.last.targetVocabularyId!,
      );
      expect(g3Item.khmerWord, gates.last.formedWord);
      expect(g3Item.syllables, gates.last.targetTiles);
    },
  );

  test(
    'Elephant Sanctuary gates align with curated Level 5 Khmer puzzle assignments',
    () async {
      final sanctuary = testLevel(fifthLevelId);
      final gates = sanctuary.puzzleGates;
      final questions = service.getAssignedQuestionsForLevel(fifthLevelId);
      expect(questions.map((q) => q.gateId), gates.map((g) => g.gateId));
      final g1Item = await repository.getByIdOrThrow(
        questions.first.targetVocabularyId!,
      );
      expect(g1Item.khmerWord, gates.first.formedWord);
      expect(g1Item.syllables, gates.first.targetTiles);
      final g3Item = await repository.getByIdOrThrow(
        questions.last.targetVocabularyId!,
      );
      expect(g3Item.khmerWord, gates.last.formedWord);
    },
  );

  test(
    'the host can prepare all five mazes using offline puzzle requests',
    () async {
      final loader = MazeLevelLoader();
      expect(loader.playableLevelIds, orderedEquals(expected.keys));
      expect(loader.hasLevel('level_06'), isFalse);
      for (final levelId in expected.keys) {
        final maze = await loader.loadPlayable(levelId);
        expect(maze.requests.keys, orderedEquals(['G1', 'G2', 'G3']));
        // PlayableMaze supplies its own introductory lessons on Village Trail.
        if (levelId == firstLevelId) continue;
        for (final gate in service.getAssignedQuestionsForLevel(levelId)) {
          expect(
            maze.requests[gate.gateId]?.toJson(),
            gate.toRequest().toJson(),
          );
        }
      }
    },
  );

  test('each level has ordered, immutable and globally distinct targets', () {
    expect(levelIds, orderedEquals(expected.keys));
    final seen = <String>{};
    for (final entry in expected.entries) {
      final maze = testLevel(entry.key);
      final profile = service.getProfileForLevel(entry.key);
      expect(maze.levelNumber, profile.levelNumber);
      final questions = service.getAssignedQuestionsForLevel(entry.key);
      expect(
        questions.map((q) => q.gateId),
        orderedEquals(maze.puzzleGates.map((g) => g.gateId)),
      );
      expect(questions.map((q) => q.targetVocabularyId), entry.value);
      expect(questions.clear, throwsUnsupportedError);
      for (final (index, question) in questions.indexed) {
        expect(question.levelId, entry.key);
        expect(question.gateId, 'G${index + 1}');
        expect(question.order, index + 1);
        expect(question.difficulty, profile.difficulty);
        expect(
          service
              .buildRequestForCheckpoint(
                levelId: entry.key,
                checkpointOrder: index + 1,
              )
              ?.toJson(),
          question.toRequest().toJson(),
        );
        if (question.targetVocabularyId case final targetId?) {
          expect(seen.add(targetId), isTrue);
        }
        expect(question.difficulty, switch (entry.key) {
          'level_01' => PuzzleDifficulty.easy,
          'level_05' => PuzzleDifficulty.hard,
          _ => PuzzleDifficulty.medium,
        });
        final expectedType = switch ((entry.key, question.gateId)) {
          ('level_01', 'G1') ||
          ('level_04', 'G1') ||
          ('level_05', 'G3') => PuzzleType.pictureMatching,
          ('level_01', 'G2') ||
          ('level_04', 'G2') ||
          ('level_05', 'G2') => PuzzleType.wordMatching,
          ('level_02', 'G3') ||
          ('level_03', 'G3') ||
          ('level_04', 'G3') ||
          ('level_05', 'G1') => PuzzleType.syllableOrdering,
          _ => PuzzleType.shortWordBuilding,
        };
        expect(question.puzzleType, expectedType);
        final restored = PuzzleAssignment.fromJson(
          jsonDecode(jsonEncode(question)),
        );
        expect(restored.toJson(), question.toJson());
        expect(restored.toRequest().toJson(), question.toRequest().toJson());
      }
    }
  });

  test('malformed assignment metadata is rejected', () {
    final json = service
        .getAssignedQuestionsForLevel('level_01')
        .first
        .toJson();
    for (final invalid in [
      {'order': 0},
      {'order': '1'},
      {'gateId': ''},
      {'levelId': ' '},
      {'targetVocabularyId': null},
      {'difficulty': 'unknown'},
      {'puzzleType': 'unknown'},
      {'category': 3},
    ]) {
      expect(
        () => PuzzleAssignment.fromJson({...json, ...invalid}),
        throwsFormatException,
      );
    }
  });

  for (final entry in expected.entries) {
    final levelId = entry.key;
    for (final (index, target) in entry.value.indexed) {
      final gateId = 'G${index + 1}';
      test(
        '$levelId $gateId loads verified ${target ?? 'word pairs'} and validates cleanly',
        () async {
          final request = service.buildRequestForCheckpoint(
            levelId: levelId,
            gateId: gateId,
          )!;
          expect(request.levelId, levelId);
          expect(request.configuration.onlyVerifiedSpelling, isTrue);
          expect(request.configuration.onlyVerifiedMeaning, isTrue);
          expect(request.configuration.requireVerifiedSyllables, isTrue);
          final restored = PuzzleRequest.fromJson(
            jsonDecode(jsonEncode(request)),
          );
          expect(
            KhmerPuzzleScreen.fromRequest(
              request: restored,
            ).effectiveRequest.toJson(),
            request.toJson(),
          );

          final outcome = await adapter.loadPuzzleForCheckpoint(
            levelId: levelId,
            gateId: gateId,
          );
          expect(outcome.isSuccess, isTrue, reason: outcome.error?.message);
          final puzzle = outcome.puzzle!;
          final ordered = await adapter.loadPuzzleForCheckpoint(
            levelId: levelId,
            checkpointOrder: index + 1,
          );
          expect(ordered.puzzle?.type, request.puzzleType);
          final prompt = outcome.presentation!;
          expect(prompt, same(puzzle.prompt));
          for (final option in [...prompt.options, ...prompt.rightOptions]) {
            expect(option.id, matches(RegExp(r'^(opt|left|right)_[0-9]+$')));
            expect(option.imagePath, isEmpty);
          }
          expect(prompt.type, request.puzzleType);
          expect(prompt.difficulty, request.difficulty);
          final settings = service.getSettingsForLevel(levelId);
          expect(prompt.maxHints, settings.maxHints);
          expect(prompt.maxAttempts, settings.maxAttempts);
          if (target != null) {
            expect(prompt.puzzleId, isNot(contains(target)));
          }

          if (request.puzzleType == PuzzleType.wordMatching) {
            expect(request.configuration.targetVocabularyId, isNull);
            final expectedPairs = switch (levelId) {
              'level_01' => 3,
              'level_05' => 5,
              _ => 4,
            };
            expect(prompt.options, hasLength(expectedPairs));
            expect(prompt.rightOptions, hasLength(expectedPairs));
            expect(puzzle.answerKey.expectedPairs, hasLength(expectedPairs));
            expect(
              request.category,
              levelId == 'level_05' ? 'daily_life' : 'food',
            );
            PuzzleSubmissionOutcome? finalOutcome;
            for (final pair in puzzle.answerKey.expectedPairs.entries) {
              final item = puzzle.answerKey.itemsByOptionId[pair.key]!;
              expect(item.category, request.category);
              expect(
                settings.allowedVocabularyTiers,
                contains(item.difficulty),
              );
              expect(item.verification.isSpellingVerified, isTrue);
              expect(item.verification.isMeaningVerified, isTrue);
              expect(item.verification.areSyllablesVerified, isTrue);
              expect(
                KhmerTextUtils.hasValidSyllableSegments(
                  item.khmerWord,
                  item.syllables,
                ),
                isTrue,
              );
              expect(
                (await rootBundle.load(item.imagePath)).lengthInBytes,
                greaterThan(0),
              );
              finalOutcome = adapter.submitAnswer(
                request: request,
                puzzle: puzzle,
                leftOptionId: pair.key,
                rightOptionId: pair.value,
              );
            }
            expect(finalOutcome?.completionEvent?.isPassed, isTrue);
            expect(finalOutcome?.completionEvent?.levelId, levelId);
            return;
          }

          final item = await repository.getByIdOrThrow(target!);
          expect(request.category, item.category);
          expect(
            service.getSettings(request.difficulty).allowedVocabularyTiers,
            contains(item.difficulty),
          );
          if (levelId != 'level_03') {
            expect(request.difficulty, item.difficulty);
          }
          expect(request.configuration.targetVocabularyId, target);
          expect(item.verification.isSpellingVerified, isTrue);
          expect(item.verification.isMeaningVerified, isTrue);
          expect(item.verification.areSyllablesVerified, isTrue);
          expect(
            KhmerTextUtils.hasValidSyllableSegments(
              item.khmerWord,
              item.syllables,
            ),
            isTrue,
          );
          expect(item.englishMeaning, isNotEmpty);
          expect(item.definitionKm, isNotEmpty);
          // A substring check would misidentify តា inside ម្តាយ as an answer.
          expect(item.definitionKm, isNot(item.khmerWord));
          expect(
            (await rootBundle.load(item.imagePath)).lengthInBytes,
            greaterThan(0),
          );
          expect(puzzle.targetVocabulary.id, target);
          expect(ordered.puzzle?.targetVocabulary.id, target);

          if (request.puzzleType == PuzzleType.pictureMatching) {
            expect(prompt.promptImagePath, item.imagePath);
            expect(
              prompt.options,
              hasLength(service.getSettings(request.difficulty).optionCount),
            );
            expect(prompt.rightOptions, isEmpty);
            final submit = adapter.submitAnswer(
              request: request,
              puzzle: puzzle,
              selectedOptionId: puzzle.answerKey.correctOptionId,
            );
            expect(submit.completionEvent?.isPassed, isTrue);
            expect(submit.completionEvent?.levelId, levelId);
            return;
          }

          final short = request.puzzleType == PuzzleType.shortWordBuilding;
          final tiles = short ? item.formationTiles : item.syllables;
          if (short) {
            expect(item.supportsShortWordBuilding, isTrue);
          } else {
            expect(item.supportsSyllableOrdering, isTrue);
          }
          expect(tiles.join(), item.khmerWord);

          expect(prompt.promptText, item.englishMeaning);
          expect(prompt.options, isEmpty);
          expect(prompt.rightOptions, isEmpty);
          for (final text in [
            prompt.puzzleId,
            prompt.instruction,
            prompt.promptText,
            prompt.promptImagePath,
            ...prompt.syllableChips,
          ]) {
            expect(text, isNot(contains(item.khmerWord)));
          }
          expect(prompt.syllableChips, containsAll(tiles));
          expect(
            prompt.syllableChips.take(tiles.length),
            isNot(orderedEquals(tiles)),
          );
          final submit = adapter.submitAnswer(
            request: request,
            puzzle: puzzle,
            selectedSyllables: tiles,
          );
          expect(submit.completionEvent?.isPassed, isTrue);
          expect(submit.completionEvent?.levelId, levelId);
        },
      );
    }
  }

  test(
    'missing, conflicting or unknown checkpoint keys fail without clamping',
    () async {
      expect(service.getAssignedQuestionsForLevel('level_06'), isEmpty);
      for (final (levelId, gateId, order) in <(String, String?, int?)>[
        ('', 'G1', null),
        ('level_06', 'G1', null),
        ('level_06', 'G2', null),
        ('level_06', 'G3', null),
        for (var order = 1; order <= 3; order++) ('level_06', null, order),
        ('oops1', 'G1', null),
        ('level_01', '', null),
        ('level_02', 'G4', null),
        ('level_01', 'X1', null),
        ('level_02', null, null),
        ('level_02', null, 0),
        ('level_01', null, 4),
        ('level_03', 'G4', null),
        ('level_03', null, 4),
        ('level_04', 'G4', null),
        ('level_04', null, 4),
        ('level_05', 'G4', null),
        ('level_05', null, 4),
        ('level_01', 'G1', 2),
        ('level_02', 'bad', 1),
      ]) {
        expect(
          service.buildRequestForCheckpoint(
            levelId: levelId,
            gateId: gateId,
            checkpointOrder: order,
          ),
          isNull,
        );
        final outcome = await adapter.loadPuzzleForCheckpoint(
          levelId: levelId,
          gateId: gateId,
          checkpointOrder: order,
        );
        expect(outcome.error?.code, 'INVALID_REQUEST');
        expect(outcome.puzzle, isNull);
        expect(outcome.presentation, isNull);
      }
    },
  );

  testWidgets('all assigned Khmer screens fit compact and wide layouts', (
    tester,
  ) async {
    final theme = AngkorPuzzleTheme.storybookThemeData();
    final khmerTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans Khmer'),
    );
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final size in [const Size(320, 568), const Size(844, 390)]) {
      tester.view.physicalSize = size;
      for (final levelId in expected.keys) {
        for (final question in service.getAssignedQuestionsForLevel(levelId)) {
          await tester.pumpWidget(
            MaterialApp(
              locale: khmerLocale,
              supportedLocales: const [khmerLocale],
              localizationsDelegates: khmerLocalizationDelegates,
              theme: khmerTheme,
              home: KhmerPuzzleScreen.fromRequest(
                request: question.toRequest(),
                adapter: adapter,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          switch (question.puzzleType) {
            case PuzzleType.pictureMatching:
              expect(find.byType(PictureMatchingWidget), findsOneWidget);
              expect(find.text('ដាក់ចម្លើយ'), findsOneWidget);
            case PuzzleType.wordMatching:
              expect(find.byType(WordMatchingWidget), findsOneWidget);
              expect(
                find.text(
                  'គូដែលបានផ្គូផ្គង: ០/${switch (levelId) {
                    'level_01' => '៣',
                    'level_05' => '៥',
                    _ => '៤',
                  }}',
                ),
                findsOneWidget,
              );
            case PuzzleType.shortWordBuilding:
            case PuzzleType.syllableOrdering:
              final item = await repository.getByIdOrThrow(
                question.targetVocabularyId!,
              );
              expect(find.text(item.definitionKm), findsOneWidget);
              expect(find.text(item.khmerWord), findsNothing);
              expect(find.byKey(const ValueKey('bank_0')), findsOneWidget);
              expect(find.text('ពិនិត្យចម្លើយ'), findsOneWidget);
          }
        }
      }
    }
  });
}
