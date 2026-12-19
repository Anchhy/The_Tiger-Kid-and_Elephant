# Score, lives and River Crossing gameplay test

ET ANCHHY · December 19, 2026 · Flutter 3.50.0 · Dart 3.14.0

## What the game records

- **Score.** Each attempt starts at zero. The existing Khmer puzzle module validates the answer and calculates the reward. The maze accepts a passed result for the active request once per puzzle ID. It checks the level, type, difficulty, assigned vocabulary, attempts, hints and score. An open puzzle, wrong answer, stale response, repeated ID or negative reward adds nothing. The Khmer HUD updates when the player returns to the maze. The result dialog shows that attempt's total.
- **Lives.** The existing Tiger capture rule gives the Kid one life per attempt. A capture changes the session to lost and the HUD to zero lives. The session stops movement, reports one Game Over and ignores further hits. Pausing or opening a puzzle freezes the maze. A wrong answer uses a puzzle attempt and leaves the maze life intact.
- **Retry.** The screen creates a new game and drops its old subscription. The game also supports an in-place retry. Both restore the spawn positions, one life, zero points and three closed gates. Previous victories and best scores survive.
- **Unlocking.** The Elephant accepts the Kid only after all three gates are solved. The first valid victory ends play and saves through the existing `LevelProgress` service. Its versioned `player_progress` record stores completed IDs, last played level and best winning scores in local Android DataStore. Replay can improve a best score. A loss or an exit cannot earn a completion.
- **Availability.** A fresh save allows Level 1. Each win unlocks the next level through Level 5. The selector checks for a playable maze separately. Winning Level 2 earns Level 3, whose launch remains disabled. The campaign stops at Level 5.

## Level 2 setup

River Crossing uses the 9 × 9 maze from `origin/chhanun` at `cd6cce8`. The grid now marks the configured Tiger spawn with `T`. The existing Flame game loads both levels, fits the complete board in a square viewport and uses the same movement, wall map, Tiger brain and Elephant detector. Loading checks dimensions, the perimeter, spawn and gate markers, patrol cells, puzzle requests and a path to each objective as the bridges open.

Coordinates below use zero-based row and column. The Kid starts at (1, 1). The Tiger starts at (3, 7) and patrols rows 3 and 5 at 0.9 seconds per tile. The Elephant waits at (7, 7).

| Gate | Position | Medium Khmer puzzle | Path opened |
|---|---|---|---|
| G1 | (1, 3) | Short word building, monkey | (2, 3) |
| G2 | (6, 3) | Short word building, star | (6, 4) |
| G3 | (6, 5) | Syllable ordering, forest | (7, 5) and (7, 6) |

The gate IDs select the verified assignments in `PuzzleDifficultyService`. The earlier water, earth and fish examples in the maze metadata do not supply the live answers. Level 1 retains its three working word matching rounds.

## Test coverage

- **Local tests** use simulated positions and puzzle events to check early victory rejection, duplicate and negative rewards, a paused collision, one loss event, keyboard movement, bridge locking on retry, score reset, save errors and replay. Progress tests cover all five unlocks, the Level 5 cap, duplicate writes, legacy records and storage reloads.
- **Android integration** uses `integration_test/level_one_test.dart` for both levels. It drives the on-screen controls, reads the loaded puzzles to select answer tiles and follows the real Tiger and Elephant events. The test leaves the Tiger active and uses the app's local storage. Run it on a fresh emulator to cover the initial lock check. A repeated run keeps existing progress.

## Results

The Android run used a fresh, read-only Android 17 API 37 emulator in landscape at 1600 × 720 pixels. Airplane mode was on, Wi-Fi and mobile data were off, and Android reported no active default network before and after the run.

| Test | Expected result | Actual result | Status |
|---|---|---|---|
| Level 2 loads | Maze, sprites and gates fit the viewport | River Crossing loaded after the Level 1 win. All three characters and the full square maze were visible. | Pass |
| Player movement | All four directions work | Touch controls moved the Kid in four directions. A widget test also drove the left arrow key. | Pass |
| Wall collision | No crossing walls or leaving the board | Holding Up against the north wall stopped the Kid at the collision boundary. | Pass |
| Pause and Resume | Maze stops and resumes | The Tiger stayed still during pause and puzzles and resumed patrolling afterward. | Pass |
| Khmer puzzle | Feedback for incorrect tiles and acceptance of correct tiles | Reversed G1 tiles showed the Khmer retry message. Correct tile order opened each bridge. | Pass |
| Score | Reward only valid solves | A wrong answer earned zero. Solving G1 on the second attempt earned 130. Three first-try solves earned 160 each on replay. Duplicate and negative rewards were rejected in widget tests. | Pass |
| Lives | Capture removes the one life | A moving Tiger caught the Kid. The HUD changed from one life to zero. | Pass |
| Game Over | Freeze once and allow Retry | Game Over paused play. No best score or unlock changed. Retry restored one life, zero points and zero cleared gates. | Pass |
| Victory | All gates and the Elephant required | Reaching the Elephant after G3 displayed Victory and saved 480 points. An early win request failed in the widget test. | Pass |
| Level progression | Only the next level unlocks | Level 2 started locked and became playable after Level 1. Level 3 was earned after Level 2 and tapping it showed the unavailable message. | Pass |
| Offline persistence | Completion and best scores survive a cold launch | The standalone APK reopened with Level 1 at 330, Level 2 at 480, Level 3 earned and Levels 4–5 locked. | Pass |

### Standalone APK and manual checks

Installed the normal debug APK with `adb install -r` to retain the campaign save. Launched it, force-stopped `com.example.tiger_kid_elephant` and launched it again. Android reported a cold start with a different process ID (5205 to 5298). The selector and the saved DataStore record agreed on both victories and scores.

Using ADB touch input on the standalone app, I replayed Level 2, held Down into the patrol route and waited for capture. Game Over showed zero lives. Retry returned the Kid to the starting area. I opened G1 and formed ស្វា on the first try for 160 points. The complete Level 2 win was verified through automated Android touch input. The extra manual replay stopped after G1. No physical phone was connected.

### Emulator limitations and repeat checks

- The emulator process exited with a segmentation fault during additional standalone movement on both SwiftShader runs. The host log reported a graphics synchronization error in `glWaitSync`. The initial campaign, cold launch and manual checks above had already finished.
- With Vulkan disabled, the offline Android campaign passed again in 74 seconds. A temporary copy of the test held the Victory screen for four seconds after verifying the save so it could be captured. The normal APK was installed again and a second cold launch preserved both scores.
- Two other renderer checks could not complete. The host GPU emulator exited during startup. The ANGLE emulator exited with an illegal instruction one second into the campaign, so Flutter reported the test and teardown as incomplete. These are emulator process failures. Their root cause and physical-device behavior remain unverified.

## Verification commands

| Command | Observed result |
|---|---|
| `flutter pub get` | Dependencies resolved. Nine newer package versions were outside the current constraints. |
| `dart format --output=none --set-exit-if-changed .` | 122 Dart files checked, zero changes. |
| `flutter analyze` | No issues found. |
| `flutter test` | All 340 tests passed. |
| `flutter devices` | Android emulator-5556, Linux and Chrome detected. |
| `flutter test --no-uninstall -d emulator-5556 --reporter expanded integration_test/level_one_test.dart` | One offline two-level campaign passed in 70 seconds. |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk`. Android SDK `apksigner verify` passed with v2 signing. |

## Screenshots

These are unedited Android emulator captures. The first and third show the integration run. The second and fourth show the standalone APK.

| First gate solved after a wrong answer | Perfect first gate on manual retry |
|---|---|
| ![One gate open, 130 points and one maze life](evidence/level2/river-crossing-score.png) | ![Correct Khmer word with three stars and 160 points](evidence/level2/khmer-reward.png) |

| All gates open on the winning attempt | Capture on the manual replay |
|---|---|
| ![Three gates open with 480 points](evidence/level2/three-gates.png) | ![Game Over with Retry, Levels and Home actions](evidence/level2/game-over.png) |

![Level 2 Victory showing 480 points on the repeat Android run](evidence/level2/victory.png)

![Level Selection after the offline cold start shows both best scores and Level 3 unavailable](evidence/level2/after-restart.png)

## Remaining work

Level 3 needs a playable maze with validated spawns, patrol and gates, matching Khmer question assignments, registration in the level factory and an end-to-end test through the Level 4 unlock. Levels 4 and 5 are also progression entries only. Physical device performance and touch testing remain unverified.
