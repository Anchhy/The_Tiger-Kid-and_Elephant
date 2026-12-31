import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = KhmerPuzzleRepository();
  final adapter = PuzzleIntegrationAdapter(
    repository: repo,
    generator: PuzzleGenerator(repository: repo, random: Random(91)),
  );
  const validator = PuzzleValidationService();

  test(
    'runtime schema passes the validator with examples pending review',
    () async {
      final raw = await rootBundle.loadString(
        'assets/data/khmer_vocabulary.json',
      );
      final report = const VocabularyValidator().validateJsonString(raw);
      expect(report.errors.map((issue) => issue.code).toSet(), isEmpty);
      expect(report.validEntries, 65);
      expect(report.totalEntries, 65);
      expect(report.missingFieldCount, 0);
      expect(report.unverifiedSpellingCount, 0);
      expect(report.unverifiedMeaningCount, 0);
      expect(report.duplicateIds, isEmpty);
      expect(report.duplicateKhmerWords, isEmpty);
      expect(report.duplicateEnglishMeanings, isEmpty);
      expect(report.unverifiedExampleCount, 65);
      expect(report.unverifiedSyllableCount, 11);
      expect(report.warnings, hasLength(76));
      expect(report.warnings.map((issue) => issue.code).toSet(), {
        'WARN_UNVERIFIED_EXAMPLE',
        'WARN_UNVERIFIED_SYLLABLES',
      });
      expect(
        raw,
        isNot(matches(RegExp(r'[\u200B-\u200F\u202A-\u202E\u2060\uFEFF]'))),
      );
    },
  );

  test('review flags match the teacher queue and verified pool', () async {
    final items = await repo.getAllVocabulary();
    const pending = {
      'father',
      'frog',
      'chair',
      'car',
      'teacher',
      'student',
      'pen',
      'bus',
      'clock',
      'crown',
      'lamp',
    };
    for (final item in items) {
      expect(item.verification.example, VerificationStatus.needsReview);
      expect(
        item.verification.syllables,
        pending.contains(item.id)
            ? VerificationStatus.needsReview
            : VerificationStatus.verified,
        reason: item.id,
      );
    }
    final pool = await repo.queryVocabulary(
      const VocabularyQuery(onlyVerifiedSyllables: true),
    );
    expect(
      pool.map((item) => item.id).toSet(),
      items.map((item) => item.id).toSet().difference(pending),
    );
  });

  test('only family synonyms overlap and cannot compete in matching', () async {
    final items = await repo.getAllVocabulary();
    final owners = <String, Set<String>>{};
    for (final item in items) {
      expect(item.acceptedAnswers, contains(item.englishMeaning));
      expect(
        item.acceptedAnswers.toSet(),
        hasLength(item.acceptedAnswers.length),
      );
      for (final answer in item.allAcceptedMeanings) {
        final key = KhmerTextUtils.normalizeKhmerText(answer).toLowerCase();
        (owners[key] ??= {}).add(item.id);
      }
    }
    owners.removeWhere((_, ids) => ids.length == 1);
    expect(owners, {
      'father': {'father', 'dad'},
      'dad': {'father', 'dad'},
      'grandfather': {'grandfather', 'ta'},
      'grandpa': {'grandfather', 'ta'},
    });
    final generator = WordMatchingGenerator(random: Random(122));
    for (final ids in owners.values) {
      for (final km in [true, false]) {
        expect(
          () => generator.generate(
            vocabularyPool: items
                .where((item) => ids.contains(item.id))
                .toList(),
            difficulty: PuzzleDifficulty.easy,
            pairCountOverride: 2,
            useKhmerDefinitions: km,
          ),
          throwsA(isA<PuzzleGenerationException>()),
        );
      }
    }
  });

  test('broken Coeng clusters fail even when concatenation matches', () {
    expect(
      KhmerTextUtils.hasValidFormationTiles('ខ្លា', ['ខ្', 'លា']),
      isFalse,
    );
    expect(
      KhmerTextUtils.hasValidFormationTiles('ខ្លា', ['ខ', '្លា']),
      isFalse,
    );
    expect(
      KhmerTextUtils.hasValidSyllableSegments('ខ្លា', ['ខ្', 'លា']),
      isFalse,
    );
    expect(KhmerTextUtils.hasValidSyllableSegments('ក្', ['ក្']), isFalse);
  });

  test('all bundled words, aliases, hints and tile combinations', () async {
    final items = await repo.getAllVocabulary();
    expect(items, hasLength(65));
    expect(items.where((v) => v.formationTiles.isNotEmpty), hasLength(21));
    final images = PictureMatchingGenerator(random: Random(21));
    for (final item in items) {
      final word = item.khmerWord;
      expect(
        item.verification.isMeaningVerified &&
            item.verification.isSpellingVerified,
        isTrue,
      );
      expect(item.englishMeaning.trim(), isNotEmpty);
      expect(item.exampleKm, contains(word));
      expect(item.definitionKm, isNot(word));
      expect(
        item.imagePath,
        matches(RegExp(r'^assets/images/vocabulary/[a-z_]+\.png$')),
      );
      expect(item.syllables.join(), word);
      expect(
        KhmerTextUtils.hasValidSyllableSegments(word, item.syllables),
        isTrue,
      );
      expect(item.hints.orderedHints.toSet(), hasLength(3));
      for (final clue in [item.hint, ...item.hints.orderedHints]) {
        expect(clue, isNot(contains(word)), reason: item.id);
        for (final meaning in item.allAcceptedMeanings) {
          expect(
            clue,
            isNot(
              matches(
                RegExp(
                  r'\b' + RegExp.escape(meaning) + r'\b',
                  caseSensitive: false,
                ),
              ),
            ),
            reason: item.id,
          );
        }
      }
      for (final valid in [word, ...item.allAcceptedMeanings]) {
        final spaced = valid.toUpperCase().replaceAll(' ', ' \t ');
        expect(
          validator
              .validateMeaningText(
                target: item,
                submittedMeaning: ' \n$spaced  ',
              )
              .isCorrect,
          isTrue,
        );
      }
      for (final invalid in [
        '',
        '  ',
        '$word\u200B',
        '$word\u17D2',
        '$word?',
        'x',
        ...items.where((v) => v.id != item.id).map((v) => v.khmerWord),
      ]) {
        expect(
          validator
              .validateMeaningText(target: item, submittedMeaning: invalid)
              .isCorrect,
          isFalse,
        );
      }
      final picture = images.generate(
        vocabularyPool: items,
        difficulty: item.difficulty,
        targetVocabularyId: item.id,
        requireImage: false,
      );
      for (final option in picture.prompt.options) {
        final correct = option.label == word;
        expect(
          validator
              .validateSubmission(puzzle: picture, selectedOptionId: option.id)
              .isSolved,
          correct,
        );
        expect(option.imagePath, isEmpty);
        if (!correct) {
          expect(
            picture.answerKey.itemsByOptionId[option.id]!.imagePath,
            isNot(item.imagePath),
          );
        }
      }
      if (item.syllables.length > 1) {
        expect(
          validator
              .validateSyllableOrder(
                target: item,
                selectedSyllables: item.syllables,
              )
              .isCorrect,
          isTrue,
        );
        expect(
          validator
              .validateSyllableOrder(
                target: item,
                selectedSyllables: item.syllables.reversed.toList(),
              )
              .isCorrect,
          isFalse,
        );
      }
      final tiles = item.formationTiles;
      if (tiles.isEmpty) {
        expect(item.distractorTiles, isEmpty);
        continue;
      }
      expect(item.distractorTiles, hasLength(2));
      for (final tile in item.distractorTiles) {
        expect(tile, matches(RegExp(r'^[\u17B6-\u17C5]$')), reason: item.id);
      }
      expect(tiles.join(), word);
      expect(KhmerTextUtils.hasValidFormationTiles(word, tiles), isTrue);
      final bank = [...tiles, ...item.distractorTiles];
      expect(bank.toSet(), hasLength(bank.length));
      final solutions = <List<String>>[];
      void tryTiles(List<String> selected) {
        if (selected.length < tiles.length) {
          for (final tile in bank.where((tile) => !selected.contains(tile))) {
            tryTiles([...selected, tile]);
          }
          return;
        }
        final valid = validator.validateShortWordTiles(
          target: item,
          selectedTiles: selected,
          expectedTiles: tiles,
          availableTiles: bank,
        );
        expect(valid.isCorrect, selected.join() == word);
        if (valid.isCorrect) solutions.add(selected);
      }

      tryTiles([]);
      expect(solutions, [tiles]);
    }
  });

  test(
    'matching rounds have unambiguous meanings and reject mismatched pairs',
    () async {
      final pool = await repo.getAllVocabulary();
      final generator = WordMatchingGenerator(random: Random(11));
      for (final km in [false, true]) {
        for (final difficulty in PuzzleDifficulty.values) {
          for (var round = 0; round < 12; round++) {
            final puzzle = generator.generate(
              vocabularyPool: pool,
              difficulty: difficulty,
              useKhmerDefinitions: km,
            );
            final seen = <String>{};
            for (final left in puzzle.prompt.options) {
              final item = puzzle.answerKey.itemsByOptionId[left.id]!;
              for (final meaning in item.allAcceptedMeanings) {
                expect(seen.add(meaning.toLowerCase()), isTrue);
              }
              for (final right in puzzle.prompt.rightOptions) {
                final check = validator.validateSubmission(
                  puzzle: puzzle,
                  leftOptionId: left.id,
                  rightOptionId: right.id,
                );
                expect(
                  check.isSolved,
                  right.label == (km ? item.definitionKm : item.englishMeaning),
                );
              }
            }
          }
        }
      }
    },
  );

  for (final mode in PuzzleType.values) {
    test('invalid submissions and replays cannot complete $mode', () async {
      final request = PuzzleRequest(
        levelId: 'audit',
        puzzleType: mode,
        difficulty: PuzzleDifficulty.easy,
      );
      final load = await adapter.loadPuzzle(request);
      final puzzle = load.puzzle!;
      final prompt = load.presentation!;
      final key = puzzle.answerKey;
      final pairs = key.expectedPairs.entries.toList();
      PuzzleSubmissionOutcome submit({
        int attempts = 1,
        int hints = 0,
        Set<String> done = const {},
        bool empty = false,
      }) => adapter.submitAnswer(
        request: request,
        puzzle: puzzle,
        attempts: attempts,
        hintsUsed: hints,
        selectedOptionId: empty ? '' : key.correctOptionId,
        leftOptionId: empty ? '' : pairs.firstOrNull?.key,
        rightOptionId: empty ? '' : pairs.firstOrNull?.value,
        selectedSyllables: empty ? [] : key.expectedSyllables,
        completedPairIds: done,
      );
      final invalid = [
        adapter.submitAnswer(
          request: request,
          puzzle: puzzle,
          selectedOptionId: 'opt_999',
          leftOptionId: 'left_-1',
          rightOptionId: 'right_999',
          selectedSyllables: const ['?'],
          attempts: prompt.maxAttempts,
        ),
        submit(empty: true, attempts: prompt.maxAttempts),
        submit(attempts: 0),
        submit(attempts: prompt.maxAttempts + 1),
        submit(hints: -1),
        submit(hints: prompt.maxHints + 1),
        if (pairs.isNotEmpty)
          submit(done: {'fake1', 'fake2', 'fake3', 'fake4'}),
      ];
      for (final outcome in invalid) {
        expect(
          outcome.result!.validationStatus,
          AnswerValidationStatus.invalidInput,
        );
        expect(outcome.result!.isSolved, isFalse);
        expect(outcome.completionEvent, isNull);
      }
      expect(prompt.puzzleId, isNot(contains(puzzle.targetVocabulary.id)));
      for (final option in [...prompt.options, ...prompt.rightOptions]) {
        expect(option.imagePath, isEmpty);
      }
      final done = <String>{};
      for (final pair in pairs.skip(1)) {
        final partial = adapter.submitAnswer(
          request: request,
          puzzle: puzzle,
          leftOptionId: pair.key,
          rightOptionId: pair.value,
          completedPairIds: done,
        );
        expect(partial.result!.isSolved, isTrue);
        expect(partial.completionEvent, isNull);
        done.addAll([pair.key, pair.value]);
        final repeat = adapter.submitAnswer(
          request: request,
          puzzle: puzzle,
          leftOptionId: pair.key,
          rightOptionId: pair.value,
          // Even if a client forgets the matched IDs, a pair cannot score twice.
          attempts: prompt.maxAttempts,
        );
        expect(repeat.result!.isDuplicate, isTrue);
        expect(repeat.completionEvent, isNull);
      }
      final solved = submit(done: done);
      expect(solved.completionEvent!.isPassed, isTrue);
      expect(solved.result!.score, solved.completionEvent!.score);
      expect(solved.completionEvent!.reward!.starsEarned, 3);
      final next = (await adapter.loadPuzzle(request)).puzzle!;
      final wrong = adapter.submitAnswer(
        request: request,
        puzzle: next,
        attempts: next.prompt.maxAttempts,
        selectedOptionId: next.prompt.options
            .where((o) => o.id != next.answerKey.correctOptionId)
            .firstOrNull
            ?.id,
        leftOptionId: next.prompt.options.firstOrNull?.id,
        rightOptionId: next.prompt.rightOptions
            .where(
              (o) =>
                  o.id !=
                  next.answerKey.expectedPairs[next.prompt.options.first.id],
            )
            .firstOrNull
            ?.id,
        selectedSyllables: next.answerKey.expectedSyllables.reversed.toList(),
      );
      expect(wrong.completionEvent!.isFailed, isTrue);
      expect(wrong.completionEvent!.score, 0);
      expect(wrong.completionEvent!.starsEarned, 0);
      expect(
        wrong.completionEvent!.reward!.toJson(),
        PuzzleReward.none.toJson(),
      );
      final replay = submit(done: done);
      expect(replay.result!.isDuplicate, isTrue);
      expect(replay.completionEvent, isNull);
    });
  }
}
