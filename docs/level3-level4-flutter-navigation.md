# Flutter navigation for Levels 3 and 4

ET ANCHHY · 22 December 2026 · Branch `anchhy`

## Campaign status

**Levels 3 and 4 are unavailable in this build.** The fetched branches contain two campaign mazes. The Jungle and Temple palettes and general difficulty profiles exist, but the two new boards and curated checkpoint assignments are missing. A theme preview plays Village Trail and cannot earn campaign progress.

| Card | Appearance | What a player can do |
| --- | --- | --- |
| 1 · Village Trail | Classic | Start or replay |
| 2 · River Crossing | Classic | Play after winning Level 1 |
| 3 · ព្រៃឈើ | Jungle | Winning Level 2 earns access. The card reports unavailable until the maze and questions pass validation. |
| 4 · ប្រាសាទបុរាណ | Temple | Locked until a Level 3 win. An existing unlock alone cannot start a missing board. |
| 5 | Classic | Planned. Winning Level 4 earns access, but no maze is registered. |

## Navigation and lifecycle

Home pushes the existing `LevelSelectionScreen` with Flutter's `Navigator`. The screen reads `LevelProgress` and prepares each registered maze separately. The five cards show locks, completions, replay availability and saved scores. One bad file leaves the other cards usable. A locked or unavailable tap displays a Khmer message and leaves the save untouched.

The selector checks the exact ID against `levelIds`, the saved unlock and the prepared maze. It pushes one `GameScreen` and passes the same ID to the game factory. The factory checks the ID before constructing a fresh `VillageTrailGame.fromMaze`. A second tap during navigation cannot push another game. The HUD uses the level number and theme. Each new attempt starts with one life, zero score and no cleared gates.

The existing game screen pauses for a puzzle, applies its level palette and ignores stale results. Retry cancels the previous outcome subscription, removes the gate listener and mounts a new game. Back and Levels return to the existing selector, which reloads progress. Home pops to the first route. The Flame widget owns game disposal. The loader caches validated configuration and requests, while every attempt owns its own game state and puzzle rounds.

## Maze and Khmer puzzle checks

`MazeLevelLoader.loadPlayable` uses the existing JSON parser and `LevelConfig.validateMaze` to check dimensions, enclosed boundaries, spawn markers, patrols, safe cells, gate placement, paths and the Elephant. `PlayableMaze` binds each gate to its level-specific request. Village Trail keeps its category matching lessons. Other levels require curated gate assignments. The loader generates a trial puzzle from the offline Khmer vocabulary and checks its target before making the card playable. The game and puzzle route use those same request settings. A targeted word-matching round includes its assigned word and reports that target even when a different pair is solved last.

### Remaining teammate work

1. Supply `assets/data/mazes/level_03.json` and `assets/data/mazes/level_04.json` with the matching level numbers, spawn points, patrols, gates and goal. The asset directory is already bundled.
2. Supply matching entries in `PuzzleDifficultyService` for every gate under `level_03` and `level_04`. Once assignments exist, the loader checks the corresponding file automatically. A missing or invalid file stays unavailable.
3. Verify any level-specific mechanics against the shared Flame session. Replace the current unavailable-card expectations and preview checks as each real board arrives. Play each route on Android, including capture, Retry, puzzle rewards, victory and restart. The current tests cannot establish the difficulty or playability of either future maze.

## Offline saves

`LevelProgress.local()` keeps the existing serialized SharedPreferences record. A campaign launch records the last level played. Only `elephantReached` after all gates and actual goal contact triggers a victory save. Game Over, Back, leaving a puzzle and previews cannot award a completion. Replays keep the best score. Repeated victories cannot skip ahead. The result dialog waits for the save and offers a retry on failure.

## Changes

| Area | Files |
| --- | --- |
| Created | `lib/features/gameplay/config/playable_maze.dart`, `test/level_navigation_test.dart`, `docs/evidence/level-navigation/after-restart.png`, this report |
| Modified under `lib/features/gameplay/` | `config/level_config.dart`, `config/maze_level_loader.dart`, `level_game_factory.dart` |
| Modified under `lib/features/khmer_puzzle/` | `generators/word_matching_generator.dart`, `services/puzzle_generator.dart`, `integration/puzzle_completion_event.dart`, `integration/puzzle_integration_adapter.dart`, `screens/khmer_puzzle_screen.dart` |
| Other modifications | `lib/screens/level_selection_screen.dart`, `test/widget_test.dart`, `test/services/level_progress_test.dart`, `integration_test/level_one_test.dart` |

## Verification

The fixture campaign in `test/level_navigation_test.dart` uses copies of the two existing layouts with test numbers 3 and 4 and test-only checkpoint assignments. It uses an in-memory save, real Flutter routes, the Flame game, bundled Khmer vocabulary and puzzle controls. It checks movement against a wall, moving Tigers, capture, Back, Retry and replay. For deterministic wins, it disables the Tiger after Retry and moves the Kid to each gate and the goal. The test taps the correct answers and verifies gate rewards, the victory dialog, saved scores and ordered unlocks. These fixtures are outside the APK.

| Check | Local result |
| --- | --- |
| `flutter pub get` | Passed on Flutter 3.50.0 and Dart 3.14.0. No dependency changes. |
| `dart format --output=none --set-exit-if-changed .` | 136 files checked, zero changes |
| `flutter analyze` | No issues found |
| `flutter test` | 385 tests passed, including five new tests. The save service tests cover duplicate victories for Levels 2, 3 and 4 across reloads. |
| `flutter devices` | Android 17 API 37 emulator, Linux and Chrome |
| `flutter test --no-uninstall -d emulator-5566 --reporter expanded integration_test/level_one_test.dart` | Both Android integration tests passed in 80 seconds with airplane mode enabled and no default network. |
| `flutter build apk --debug` | Passed. `build/app/outputs/flutter-apk/app-debug.apk` passed v2 signature verification and contains the vocabulary file and the Level 1 and 2 mazes. |

### Android evidence and limitations

The emulator ran both Level 1 theme previews, including wall collision, Tiger movement, a Khmer gate, score changes and checks that previews leave progress unchanged. The campaign test played Village Trail and River Crossing through touch controls, puzzles, capture, Retry and victory. All five cards appeared. Tapping the earned Level 3 and locked Level 4 left the selector open and preserved the save.

I installed the standalone debug APK with `adb install -r`, started it, force-stopped it and launched a new process. The offline record and visible cards retained both wins and best scores of 330 and 480. Android Back returned from a Level 2 replay to the selector and then Home without changing the record.

![Five campaign cards after a cold restart on the offline Android emulator](evidence/level-navigation/after-restart.png)

The first emulator process crashed during River Crossing after logging graphics buffer errors. The repeat run used SwiftShader with Vulkan disabled and completed both tests and teardown. A buffer warning also appeared on that emulator. Physical-device testing and actual Level 3 and 4 campaigns remain pending. No hosted GitHub Actions run was requested. The existing workflow runs automatically for pushes to main and pull requests targeting main.
