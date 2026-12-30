import 'dart:convert';
import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/gameplay/components/maze_scenery.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/level_config.dart';
import 'package:tiger_kid_elephant/features/gameplay/config/maze_level_loader.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_game_factory.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_outcome_events.dart';
import 'package:tiger_kid_elephant/features/gameplay/level_theme.dart';
import 'package:tiger_kid_elephant/features/gameplay/maze_skin.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';
import 'package:tiger_kid_elephant/screens/game_screen.dart';
import 'package:tiger_kid_elephant/screens/level_selection_screen.dart';
import 'package:tiger_kid_elephant/services/level_progress.dart';
import 'package:tiger_kid_elephant/ui/game_theme.dart';

import 'features/gameplay/maze_test_assets.dart';

// Test assets only. Use two distinct known boards to detect incorrect routing.
// No synthetic maze or assignment is bundled with the application.
class _Bundle extends CachingAssetBundle {
  final files = {
    'assets/data/mazes/level_03.json': jsonEncode(
      villageTrailLevel.toJson()..['levelNumber'] = 3,
    ),
    'assets/data/mazes/level_04.json': jsonEncode(
      riverCrossingLevel.toJson()..['levelNumber'] = 4,
    ),
  };

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (key == 'assets/data/mazes/level_03.json' ||
        key == 'assets/data/mazes/level_04.json') {
      return files[key] ??
          (throw FileSystemException('Missing test file', key));
    }
    return File(key).readAsStringSync();
  }

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(await loadString(key)));
}

class _Questions extends PuzzleDifficultyService {
  const _Questions({this.firstTarget = 'monkey', this.gates = 3});
  final String firstTarget;
  final int gates;

  @override
  List<PuzzleAssignment> getAssignedQuestionsForLevel(String levelId) {
    if (levelId != thirdLevelId && levelId != fourthLevelId) {
      return super.getAssignedQuestionsForLevel(levelId);
    }
    return [
      for (final q
          in super.getAssignedQuestionsForLevel(secondLevelId).take(gates))
        PuzzleAssignment.fromJson({
          ...q.toJson(),
          'levelId': levelId,
          if (q.order == 1)
            'targetVocabularyId': levelId == thirdLevelId ? firstTarget : 'cow',
        }),
    ];
  }
}

const _fixtureAssets = mazeLevelAssets;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String? stored;
  LevelProgress reopen() => LevelProgress(
    read: () async => (record: stored, legacy: 2),
    write: (value) async {
      stored = value;
    },
  );
  setUp(() => stored = null);

  test(
    'missing maze, invalid ID, wrong number and incomplete gates fail closed',
    () async {
      final bundle = _Bundle();
      final loader = MazeLevelLoader(
        bundle: bundle,
        assets: _fixtureAssets,
        puzzles: const _Questions(),
      );
      await expectLater(loader.loadPlayable('level_99'), throwsArgumentError);
      bundle.files['assets/data/mazes/level_04.json'] = bundle.files.remove(
        'assets/data/mazes/level_03.json',
      )!;
      await expectLater(
        loader.loadPlayable(thirdLevelId),
        throwsA(isA<FileSystemException>()),
      );
      await expectLater(
        loader.loadPlayable(fourthLevelId),
        throwsFormatException,
      );
      for (final questions in [
        const _Questions(gates: 2),
        const _Questions(firstTarget: 'missing'),
      ]) {
        final partial = MazeLevelLoader(
          bundle: _Bundle(),
          assets: _fixtureAssets,
          puzzles: questions,
        );
        await expectLater(
          partial.loadPlayable(thirdLevelId),
          throwsFormatException,
        );
      }
    },
  );

  test('invalid spawns, goal, gates and open edges never reach Flame', () {
    for (final number in [3, 4]) {
      final id = levelIds[number - 1];
      final source = _Bundle().files['assets/data/mazes/$id.json']!;
      for (final field in [
        'kidSpawn',
        'elephantGoal',
        'tigers',
        'puzzleGates',
        'rawAsciiGrid',
      ]) {
        final json = jsonDecode(source);
        switch (field) {
          case 'tigers':
            json[field][0]['spawnLocation']['row'] = 0;
          case 'puzzleGates':
            json[field][0]['location']['col'] = 0;
          case 'rawAsciiGrid':
            json[field][0][1] = '.';
          default:
            json[field]['row'] = 0;
        }
        expect(
          () => MazeLevelLoader.parse(jsonEncode(json), levelId: id),
          throwsFormatException,
          reason: field,
        );
      }
    }
  });

  testWidgets(
    'unavailable cards never open gameplay or write progress even after unlock',
    (tester) async {
      final progress = reopen();
      await progress.recordVictory(thirdLevelId);
      await progress.recordVictory(fourthLevelId);
      final before = stored;
      // One missing assignment set, one malformed JSON file, and no Level 5.
      final bundle = _Bundle()..files['assets/data/mazes/level_04.json'] = '{';
      final loader = MazeLevelLoader(
        bundle: bundle,
        puzzles: const _Questions(gates: 0),
        assets: {
          firstLevelId: mazeLevelAssets[firstLevelId]!,
          secondLevelId: mazeLevelAssets[secondLevelId]!,
          thirdLevelId: 'assets/data/mazes/level_03.json',
          fourthLevelId: 'assets/data/mazes/level_04.json',
        },
      );
      await _showLevels(tester, progress, loader);
      expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsNWidgets(2));
      expect(find.text('បានបញ្ចប់\nមិនទាន់អាចលេង'), findsNWidgets(2));
      for (final number in [3, 4, 5]) {
        await tester.tap(find.text(levelTitleKm(number)));
        await tester.pumpAndSettle();
        expect(find.byType(GameScreen), findsNothing);
        expect(
          find.text('កម្រិតនេះបានដោះសោហើយ។ ល្បែងមិនទាន់រួចរាល់ទេ។'),
          findsOneWidget,
        );
        expect(stored, before);
      }
    },
  );

  testWidgets(
    'fixture campaign routes 3 then 4, retries, replays and saves only real goal events',
    (tester) async {
      final progress = reopen();
      final loader = MazeLevelLoader(
        bundle: _Bundle(),
        assets: _fixtureAssets,
        puzzles: const _Questions(),
      );
      await _showLevels(tester, progress, loader);
      await tester.tap(find.text(levelTitleKm(4)));
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsNothing);
      expect(stored, isNull);

      for (final number in [3, 4]) {
        final id = levelIds[number - 1];
        final theme = LevelTheme.forLevel(id);
        final game = await _open(tester, number);
        expect(game.level, same(loader.levelFor(id)));
        expect(game.level.levelNumber, number);
        expect(game.theme, theme);
        expect(game.world.children.whereType<MazeScenery>(), hasLength(1));
        expect(
          find.text(
            number == 3
                ? MazeSkin.temple.nameKm
                : '${levelTitleKm(number)} • ${theme.label}',
          ),
          findsOneWidget,
        );
        expect(find.text('ជីវិត ១'), findsOneWidget);
        expect(find.text('ពិន្ទុ ០'), findsOneWidget);
        final tile = game.size.x / game.level.cols;
        Vector2 center(GridCoord cell) =>
            Vector2((cell.col + .5) * tile, (cell.row + .5) * tile);
        expect(game.kid!.position, center(game.level.kidSpawn));
        expect(
          game.tigers.single.spawnPosition,
          center(game.level.tigers.single.spawnLocation),
        );
        expect(game.elephantGoal!.position, center(game.level.elephantGoal));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump(const Duration(seconds: 1));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
        expect(game.kid!.position.x, tile + game.kid!.collisionSize.x / 2);
        expect(
          game.tigers.single.position,
          isNot(game.tigers.single.spawnPosition),
        );
        game.reportOutcome(LevelOutcome.elephantReached);
        expect(game.outcome, isNull);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(game.isAttached, isFalse);
        expect((await reopen().loadProgress()).highestUnlockedLevel, number);

        final lost = await _open(tester, number);
        expect(lost, isNot(same(game)));
        lost.kid!.position.setFrom(lost.tigers.single.position);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pumpAndSettle();
        expect(lost.remainingLives, 0);
        expect(find.text('ល្បែងបានបញ្ចប់'), findsOneWidget);
        expect((await reopen().loadProgress()).highestUnlockedLevel, number);
        await tester.tap(find.text('សាកម្ដងទៀត'));
        await tester.pump();
        final retry = await _mountedGame(tester, id);
        expect(lost.isAttached, isFalse);
        expect(retry, isNot(same(lost)));
        expect(retry.remainingLives, 1);
        expect(retry.puzzleScore.value, 0);
        expect(retry.clearedGates.value, 0);
        expect(retry.kid!.position, center(retry.level.kidSpawn));

        // Deterministic positioning. The real gates, puzzle UIs, scoring and
        // Elephant detector run without a timed race against the Tiger.
        retry.tigers.single.enabled = false;
        for (final (index, gate) in retry.level.puzzleGates.indexed) {
          retry.kid!.position.setFrom(center(gate.location));
          await tester.pump(const Duration(milliseconds: 16));
          await tester.pumpAndSettle();
          final screen = tester.widget<KhmerPuzzleScreen>(
            find.byType(KhmerPuzzleScreen),
          );
          expect(screen.levelId, id);
          final target = index == 0
              ? (number == 3 ? 'monkey' : 'cow')
              : (index == 1 ? 'star' : 'forest');
          expect(screen.targetVocabularyId, target);
          await _solve(tester, target);
          expect(retry.clearedGates.value, index + 1);
          expect(retry.puzzleScore.value, (index + 1) * 160);
        }
        expect((await reopen().loadProgress()).highestUnlockedLevel, number);
        retry.kid!.position.setFrom(retry.elephantGoal!.position);
        await tester.pump(const Duration(milliseconds: 16));
        retry.reportOutcome(LevelOutcome.elephantReached);
        await tester.pumpAndSettle();
        expect(find.text('ជ័យជម្នះ'), findsOneWidget);
        expect(
          find.text('បានដោះសោ${levelTitleKm(number + 1)}'),
          findsOneWidget,
        );
        final saved = await reopen().loadProgress();
        expect(saved.highestUnlockedLevel, number + 1);
        expect(saved.completedLevels, levelIds.take(number));
        expect(saved.bestScores[id], 480);
        expect(saved.lastPlayedLevel, id);
        if (number == 3) {
          await tester.tap(find.text('ជ្រើសរើសកម្រិត'));
          await tester.pumpAndSettle();
          expect(find.text('បានបញ្ចប់\nលេងម្ដងទៀត'), findsNWidgets(3));
          await _open(tester, 3);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect((await reopen().loadProgress()).encode(), saved.encode());
        } else {
          await tester.tap(find.text('ទំព័រដើម'));
          await tester.pumpAndSettle();
          expect(find.text('Home'), findsOneWidget);
          expect(retry.isAttached, isFalse);
        }
      }
    },
  );
}

Future<void> _showLevels(
  WidgetTester tester,
  LevelProgress progress,
  MazeLevelLoader loader,
) async {
  await loadMazeSprites(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: gameTheme(),
      locale: khmerLocale,
      supportedLocales: const [khmerLocale],
      localizationsDelegates: khmerLocalizationDelegates,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  LevelSelectionScreen(progress: progress, loader: loader),
            ),
          ),
          child: const Text('Home'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Home'));
  await tester.pumpAndSettle();
}

Future<VillageTrailGame> _open(WidgetTester tester, int number) async {
  final card = find.text(levelTitleKm(number));
  await tester.ensureVisible(card);
  await tester.pump();
  // Two taps in the same frame must push just one gameplay route.
  await tester.tap(card);
  await tester.tap(card, warnIfMissed: false);
  await tester.pump();
  return _mountedGame(tester, levelIds[number - 1]);
}

Future<VillageTrailGame> _mountedGame(WidgetTester tester, String id) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  expect(find.byType(GameScreen, skipOffstage: false), findsOneWidget);
  expect(tester.widget<GameScreen>(find.byType(GameScreen)).levelId, id);
  final widget = tester.widget<GameWidget<FlameGame>>(
    find.byType(GameWidget<FlameGame>),
  );
  final game = widget.game! as VillageTrailGame;
  expect(game.levelId, id);
  return game;
}

Future<void> _solve(WidgetTester tester, String target) async {
  Future<void> tap(Finder button) async {
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
  }

  if (find.byType(WordMatchingWidget).evaluate().isNotEmpty) {
    final puzzle = tester
        .widget<WordMatchingWidget>(find.byType(WordMatchingWidget))
        .puzzle!;
    expect(puzzle.targetVocabulary.id, target);
    final pairs = puzzle.answerKey.expectedPairs.entries;
    bool assigned(MapEntry<String, String> pair) =>
        puzzle.answerKey.itemsByOptionId[pair.key]!.id == target;
    for (final pair in [
      ...pairs.where(assigned),
      ...pairs.where((p) => !assigned(p)),
    ]) {
      await tap(
        find.text(
          puzzle.prompt.options.singleWhere((o) => o.id == pair.key).label,
        ),
      );
      await tap(
        find.text(
          puzzle.prompt.rightOptions
              .singleWhere((o) => o.id == pair.value)
              .label,
        ),
      );
    }
  } else {
    final puzzle = tester
        .widget<SyllableOrderingWidget>(find.byType(SyllableOrderingWidget))
        .puzzle!;
    final bank = [...puzzle.prompt.syllableChips];
    for (final tile in puzzle.answerKey.expectedSyllables) {
      final index = bank.indexOf(tile);
      bank[index] = '';
      await tap(find.byKey(ValueKey('bank_$index')));
    }
    await tap(find.text('ពិនិត្យចម្លើយ'));
  }
  await tap(find.text('ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង'));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}
