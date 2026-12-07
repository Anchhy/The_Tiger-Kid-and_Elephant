# Week 2 integration

ET ANCHHY connected the app navigation, Flame preview, and offline Khmer puzzle flow. The feature branch starts from the main branch that merged Thorn's puzzle API in PR #3. It also includes Nairith's original movement commit `aa9ceb0` so the preview can reuse `KidMovementGame` and its keyboard and drag input.

## Navigation and gameplay

**Home → Play Game → Select Level → Level 1 → Game Screen**

The temporary selector shows five levels. Level 1 opens `GameScreen(levelId: 'level_01')`. Levels 2–5 are disabled until the app has progress tracking. The game and selector each use the Navigator's back action. The app continues to request both landscape orientations on mobile.

`GameScreen` creates one Flame instance per route through `LevelGameFactory`. The factory receives the selected ID and a `PuzzleLauncher` callback. The current factory constructs `LevelPreviewGame` with that ID and uses Nairith's player, movement, and inputs. The preview runs without a Level 1 JSON asset. If a future Flame implementation fails during loading, the game screen displays a recovery message and the player can go back.

## Khmer puzzle flow

Gameplay calls the provided `PuzzleLauncher` with a `PuzzleRequest` for the active level. The Flutter host validates the request, pauses Flame, and opens `KhmerPuzzleScreen.fromRequest` on a route. The screen uses Thorn's `PuzzleIntegrationAdapter` to generate the requested puzzle from the bundled vocabulary. Players can retry or close the screen when vocabulary loading fails.

Early incorrect answers keep the puzzle open. A correct answer or exhausted attempts produces a single `PuzzleCompletionEvent`. When the puzzle closes, the awaiting game receives that event and can branch on `event.isCorrect`. Dismissing an unfinished puzzle or requesting one while the game already has a puzzle open returns `null`. The game resumes after the route closes if the puzzle host paused it.

In the movement preview, move the Kid onto the stone marker to open an easy three-pair animal word-matching round. If you close the puzzle early or use all your attempts, step off the marker and back on to retry. Matching all pairs clears the marker. **Puzzle Demo (Dev)** is a debug shortcut to the same checkpoint. The maze can pass its own checkpoint requests through the same `PuzzleLauncher`.

## Team handoff

- **Rin Nairith** can supply the maze game's constructor in `createLevelGame` or inject `gameFactory` on `GameScreen`. Pass `levelId` and retain the `PuzzleLauncher` callback. At a checkpoint, await `requestPuzzle(request)`, unlock the gate if the event is correct, and keep retry behavior for exhausted attempts. Check whether the game is still mounted after awaiting the result before changing the world.
- Add `LevelOutcomeEvents` to the maze game and call `reportOutcome(LevelOutcome.tigerCaughtKid)` or `reportOutcome(LevelOutcome.elephantReached)` when the corresponding detection fires. `GameScreen` pauses Flame and displays the first outcome.
- **Seng Chaokhun** can replace the temporary selector and add the gameplay HUD. Keep the selector's navigation contract of opening `GameScreen(levelId: selectedLevelId)` for unlocked levels and preserving back navigation. Use the actual level catalog and progress state once available.
- **Noy Chhanun** needs to provide the bundled Level 1 maze configuration, its asset path and schema, and checkpoint puzzle settings. Align its level identifier with `level_01` or update the selector and factory together.
- **Sek Thorn** already supplied the puzzle module and request and result contracts used here. The remaining coordination is to confirm the puzzle type, difficulty, and vocabulary settings for each Level 1 checkpoint when the maze JSON is ready.

## Files changed

| File | Purpose |
| --- | --- |
| `lib/screens/home_screen.dart` | Routes Play Game to the selector. |
| `lib/screens/level_selection_screen.dart` | Provides the temporary five-level selector. |
| `lib/screens/game_screen.dart` | Hosts Flame and launches puzzles, returns results, and manages pause and resume. |
| `lib/features/gameplay/level_game_factory.dart` | Defines the gameplay handoff and connects the movement preview. |
| `lib/features/khmer_puzzle/integration/puzzle_integration_adapter.dart` | Converts a missing asset to a structured load error and scopes JSON request parsing to its exception handler. |
| `lib/features/khmer_puzzle/widgets/puzzle_state_views.dart` | Adds a Close action to the shared puzzle error view. |
| `lib/features/khmer_puzzle/widgets/picture_matching_widget.dart`, `word_matching_widget.dart`, `syllable_ordering_widget.dart` | Pass the existing close action to the error view in all three puzzle modes. |
| `test/widget_test.dart` | Verifies the app routes, locked buttons, and level ID passed to Flame. |
| `test/features/gameplay/level_integration_test.dart` | Verifies puzzle success, exhausted attempts, duplicate requests, missing assets, and pause ownership. |
| `.github/workflows/flutter-ci.yml` | Runs required checks on pull requests and pushes to main and supports manual execution. |
| `docs/week2-integration.md` | Records the integration, checks, and teammate handoff. |

The existing Khmer puzzle files and tests also received Dart 3.14 formatting and replacement of deprecated Flutter Material imports with the project's `material_ui` import. These compatibility edits let the repository-wide format and analysis checks pass.

<details>
<summary>Compatibility files</summary>

| File | Change |
| --- | --- |
| `lib/features/khmer_puzzle/screens/khmer_puzzle_screen.dart` | Material import |
| `lib/features/khmer_puzzle/screens/picture_matching_screen.dart` | Material import |
| `lib/features/khmer_puzzle/screens/syllable_ordering_screen.dart` | Material import |
| `lib/features/khmer_puzzle/screens/word_matching_screen.dart` | Material import |
| `lib/features/khmer_puzzle/utils/khmer_text_utils.dart` | Material import |
| `lib/features/khmer_puzzle/widgets/angkor_puzzle_theme.dart` | Material import |
| `lib/features/khmer_puzzle/widgets/game_asset_widgets.dart` | Material import |
| `lib/features/khmer_puzzle/widgets/game_ui_components.dart` | Material import |
| `lib/features/khmer_puzzle/widgets/hint_button.dart` | Material import |
| `lib/features/khmer_puzzle/widgets/puzzle_header.dart` | Material import |
| `lib/features/khmer_puzzle/widgets/puzzle_progress.dart` | Material import |
| `lib/features/khmer_puzzle/widgets/puzzle_tactile_motion.dart` | Material import |
| `test/features/khmer_puzzle/integration/puzzle_request_flow_widget_test.dart` | Material import |
| `test/features/khmer_puzzle/khmer_puzzle_screen_test.dart` | Material import |
| `test/features/khmer_puzzle/widgets/puzzle_widgets_test.dart` | Material import |
| `lib/features/khmer_puzzle/generators/picture_matching_generator.dart` | Dart formatting |
| `lib/features/khmer_puzzle/utils/vocabulary_validator.dart` | Dart formatting |
| `test/features/khmer_puzzle/integration/puzzle_integration_test.dart` | Dart formatting |
| `test/features/khmer_puzzle/puzzle_engine_qa_test.dart` | Dart formatting |
| `test/features/khmer_puzzle/puzzle_services_test.dart` | Dart formatting |
| `test/features/khmer_puzzle/services/game_session_and_managers_test.dart` | Dart formatting |
| `test/features/khmer_puzzle/services/puzzle_session_controller_test.dart` | Dart formatting |
| `test/features/khmer_puzzle/vocabulary_dataset_test.dart` | Dart formatting |
| `test/features/khmer_puzzle/vocabulary_validator_test.dart` | Dart formatting |
| `lib/features/khmer_puzzle/screens/puzzle_integration_example_screen.dart` | Material import and Dart formatting |
| `lib/features/khmer_puzzle/screens/puzzle_preview_screen.dart` | Material import and Dart formatting |
| `lib/features/khmer_puzzle/widgets/puzzle_feedback_banner.dart` | Material import and Dart formatting |
| `lib/features/khmer_puzzle/widgets/puzzle_outcome_overlays.dart` | Material import and Dart formatting |

</details>

## Verification

Run these commands from the repository root with Flutter **3.50.0** and Dart **3.14.0**.

```bash
flutter --version
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter doctor -v
flutter devices
```

The local Dart formatting check and analyzer passed. All 110 tests passed, including the existing puzzle and movement tests. Actionlint validated the GitHub Actions workflow.

### Android on Ubuntu

Flutter Doctor recognized the Android SDK. No Android device appeared in `flutter devices`. The configured `Medium_Phone_API_37.0` emulator exited during startup because there was too little free space for userdata. A smaller software-rendered startup also failed on disk space. The host reported that `/dev/kvm` was unavailable. Android gameplay remains unverified.

On an Ubuntu machine with enough free space and KVM, run the configured emulator and select the ID reported by Flutter.

```bash
cd ~/tiger_kid_elephant
flutter pub get
flutter doctor -v
flutter emulators
flutter emulators --launch Medium_Phone_API_37.0
flutter devices
flutter run -d emulator-5554
```

Replace `emulator-5554` if the listing shows a different ID. For a USB-connected phone, enable USB debugging and approve the connection on the phone before running these commands.

```bash
adb devices -l
flutter devices
flutter run -d "$(adb -d get-serialno)"
```

Check that the app opens in landscape, Play Game opens the selector, locked levels stay on the selector, and Level 1 opens the movement preview. Run the debug puzzle and return to the game. Check both back transitions to Home.

### Chrome and Linux

The release web build passed with `flutter build web --no-pub --no-web-resources-cdn`. The debug app was served on localhost with `flutter run -d web-server --web-hostname=127.0.0.1 --web-port=8776`. A headless Chrome 158 session at 900 × 540 opened Home, confirmed levels 2–5 were locked, entered the Level 1 Flame preview, solved the Khmer puzzle, and used both back actions. The browser reported no exceptions. Run `flutter run -d chrome` to repeat the walkthrough interactively.

The Linux run with `flutter run -d linux --no-pub` stopped at missing CMake. Flutter Doctor also reported missing Clang, Ninja, and GTK 3 development libraries.
