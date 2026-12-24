import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';

import '../../gameplay/maze_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const service = PuzzleDifficultyService();
  final repository = KhmerPuzzleRepository();
  final adapter = PuzzleIntegrationAdapter(repository: repository);
  const expected = {
    'level_01': ['ta', 'hand', 'cow'],
    'level_02': ['monkey', 'star', 'forest'],
    'level_03': ['mountain', 'flower', 'rain'],
  };

  setUpAll(() async {
    await repository.getAllVocabulary();
    final fonts = FontLoader('Noto Sans Khmer')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Bold.ttf'));
    await fonts.load();
  });

  test(
    'Village Trail matches the active maze gates and curated tiles',
    () async {
      final gates = villageTrailLevel.puzzleGates;
      final questions = service.getAssignedQuestionsForLevel(firstLevelId);
      expect(questions.map((q) => q.gateId), gates.map((g) => g.gateId));
      for (final (index, gate) in gates.indexed) {
        final item = await repository.getByIdOrThrow(
          questions[index].targetVocabularyId,
        );
        expect(item.khmerWord, gate.formedWord);
        expect(item.formationTiles, gate.targetTiles);
        expect(item.isSingleSyllable, isTrue);
      }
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
        questions.first.targetVocabularyId,
      );
      expect(g1Item.khmerWord, gates.first.formedWord);
      expect(g1Item.formationTiles, gates.first.targetTiles);
    },
  );

  test('each level has ordered, immutable and globally distinct targets', () {
    final seen = <String>{};
    for (final entry in expected.entries) {
      final questions = service.getAssignedQuestionsForLevel(entry.key);
      expect(questions.map((q) => q.targetVocabularyId), entry.value);
      expect(questions.clear, throwsUnsupportedError);
      for (final (index, question) in questions.indexed) {
        expect(question.levelId, entry.key);
        expect(question.gateId, 'G${index + 1}');
        expect(question.order, index + 1);
        expect(seen.add(question.targetVocabularyId), isTrue);
        expect(
          question.difficulty,
          entry.key == 'level_01'
              ? PuzzleDifficulty.easy
              : PuzzleDifficulty.medium,
        );
        expect(
          question.puzzleType,
          const {'forest', 'rain'}.contains(question.targetVocabularyId)
              ? PuzzleType.syllableOrdering
              : PuzzleType.shortWordBuilding,
        );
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
        '$levelId $gateId loads verified $target and accepts its tiles',
        () async {
          final item = await repository.getByIdOrThrow(target);
          final request = service.buildRequestForCheckpoint(
            levelId: levelId,
            gateId: gateId,
          )!;
          expect(request.levelId, levelId);
          expect(request.category, item.category);
          expect(
            service.getSettings(request.difficulty).allowedVocabularyTiers,
            contains(item.difficulty),
          );
          if (levelId != 'level_03') {
            expect(request.difficulty, item.difficulty);
          }
          expect(request.configuration.targetVocabularyId, target);
          expect(request.configuration.onlyVerifiedSpelling, isTrue);
          expect(request.configuration.onlyVerifiedMeaning, isTrue);
          expect(request.configuration.requireVerifiedSyllables, isTrue);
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

          final short = request.puzzleType == PuzzleType.shortWordBuilding;
          final tiles = short ? item.formationTiles : item.syllables;
          if (short) {
            expect(item.supportsShortWordBuilding, isTrue);
          } else {
            expect(item.supportsSyllableOrdering, isTrue);
          }
          expect(tiles.join(), item.khmerWord);
          expect(
            (await rootBundle.load(item.imagePath)).lengthInBytes,
            greaterThan(0),
          );

          final outcome = await adapter.loadPuzzleForCheckpoint(
            levelId: levelId,
            gateId: gateId,
          );
          expect(outcome.isSuccess, isTrue, reason: outcome.error?.message);
          final puzzle = outcome.puzzle!;
          expect(puzzle.targetVocabulary.id, target);
          final ordered = await adapter.loadPuzzleForCheckpoint(
            levelId: levelId,
            checkpointOrder: index + 1,
          );
          expect(ordered.puzzle?.targetVocabulary.id, target);

          final prompt = outcome.presentation!;
          expect(prompt.type, request.puzzleType);
          expect(prompt.difficulty, request.difficulty);
          expect(prompt.puzzleId, isNot(contains(target)));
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
      expect(service.getAssignedQuestionsForLevel('level_04'), isEmpty);
      for (final (levelId, gateId, order) in <(String, String?, int?)>[
        ('', 'G1', null),
        ('level_04', 'G1', null),
        ('oops1', 'G1', null),
        ('level_01', '', null),
        ('level_02', 'G4', null),
        ('level_01', 'X1', null),
        ('level_02', null, null),
        ('level_02', null, 0),
        ('level_01', null, 4),
        ('level_03', 'G4', null),
        ('level_03', null, 4),
        ('level_01', 'G1', 2),
        ('level_02', 'bad', 1),
      ]) {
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
          final item = await repository.getByIdOrThrow(
            question.targetVocabularyId,
          );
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
          expect(find.text(item.definitionKm), findsOneWidget);
          expect(find.text(item.khmerWord), findsNothing);
          expect(find.byKey(const ValueKey('bank_0')), findsOneWidget);
          expect(find.text('ពិនិត្យចម្លើយ'), findsOneWidget);
        }
      }
    }
  });
}
