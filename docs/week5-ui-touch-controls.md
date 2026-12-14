# Week 5 UI, level unlocking, and touch controls

ET ANCHHY · The Tiger, Kid, and Elephant

## Level 1

- The landscape screen fits the full maze at the board’s aspect ratio. The HUD and the right-side direction pad have their own space inside the safe area. On portrait browser windows, the pad moves below the board.
- The Khmer HUD shows the current level, cleared gates, and the total score reported by solved gate puzzles. The score appears after the first scored puzzle. The maze has no lives counter. The puzzle screens continue to show their own remaining attempts, hints, and feedback.
- The pause button freezes the Kid and Tiger and clears held input. Resume restores keyboard focus. Opening a puzzle pauses the maze until the puzzle route closes. Victory and Game Over keep the existing Replay, Retry, Levels, and Home actions.
- The screen still uses the existing Flame camera, Village Trail configuration, wall resolver, Tiger AI, Elephant goal detector, and Khmer puzzle adapter. The changes use the bundled Noto Sans Khmer font, Angkor theme, and game art.

## Offline level progress

| Level | Fresh installation | Unlock condition |
| --- | --- | --- |
| 1 | Playable | Available on first launch |
| 2 | Locked | Win Level 1 |
| 3 | Locked | Win Level 2 |
| 4 | Locked | Win Level 3 |
| 5 | Locked | Win Level 4 |

The app saves the highest completed level using [SharedPreferencesAsync](https://pub.dev/packages/shared_preferences), with DataStore Preferences on Android. Missing or invalid data starts with Level 1. The repository validates level IDs, processes writes in order, and ignores duplicate and older victories. Level 5 is the last entry. If a save fails, the victory dialog offers a retry.

On Android, the Elephant goal reports victory after all three gates are cleared. The selector reloads saved progress when the player returns. Locked cards tell players which previous level to finish. Levels 2–5 still need their gameplay configurations. An earned unlock for one of those levels gets a separate status and cannot launch a maze.

## Touch input

Each direction button tracks its active fingers and sends their directions to the existing `MovementState`. A press starts movement, holding keeps it active, and lifting or sliding outside the original button releases that direction. Sliding back in requires a fresh press. Simultaneous holds use the existing normalized movement vector. A cancelled gesture drops held touch directions.

Pause, puzzle and result screens, backgrounding, navigation, retry, and disposal clear held movement. Late pointer events from a previous attempt are ignored. Arrow keys, WASD, sprint, drag, frame timing, and wall collision still use the existing gameplay code.

## Changed files

| Area | Paths |
| --- | --- |
| App and screens | `lib/main.dart`, `lib/screens/home_screen.dart`, `lib/screens/level_selection_screen.dart`, `lib/screens/game_screen.dart` |
| HUD, controls, and feedback | `lib/ui/gameplay_hud.dart`, `lib/ui/direction_pad.dart`, `lib/ui/level_result_dialog.dart`, `lib/features/khmer_puzzle/widgets/puzzle_feedback_banner.dart` |
| Gameplay data and progress | `lib/features/gameplay/config/level_config.dart`, `lib/features/gameplay/level_game_factory.dart`, `lib/services/level_progress.dart` |
| Dependencies | `pubspec.yaml`, `pubspec.lock`, `linux/flutter/generated_plugins.cmake`, `macos/Flutter/GeneratedPluginRegistrant.swift`, `windows/flutter/generated_plugins.cmake` |
| Tests | `test/widget_test.dart`, `test/services/level_progress_test.dart`, `test/ui/direction_pad_test.dart`, `test/features/gameplay/level_integration_test.dart`, `integration_test/level_one_test.dart` |
| Documentation and screenshots | `docs/week5-ui-touch-controls.md`, `docs/evidence/week5/` |

## Verification

Run from the repository root with Flutter 3.50.0. Use the Android device ID printed by `flutter devices`.

```sh
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter devices
flutter test -d emulator-5556 integration_test/level_one_test.dart
flutter build apk --debug
flutter run -d chrome
```

### Results

| Check | Result |
| --- | --- |
| `flutter pub get` | Passed. Resolved the local preferences plugin and its platform dependencies. |
| `dart format --output=none --set-exit-if-changed .` | Passed. 112 Dart files checked, zero changes. |
| `flutter analyze` | Passed. No issues found. |
| `flutter test` | Passed. 295 unit and widget tests. |
| `flutter devices` | Detected Android, Chrome, and Linux. |
| `flutter test -d emulator-5556 --reporter expanded integration_test/level_one_test.dart` | Passed on the Android 17 API 37 emulator. Covered touch press, hold, release, and cancellation, pausing during movement, all three puzzle gates, Victory, Game Over, Retry, Home, and the stored unlock after reopening the app. |
| `flutter test -d 10AEA825ZJ000MY --reporter expanded integration_test/level_one_test.dart` | The APK compiled. The phone disconnected during installation and ADB reported that the device could not be found, so this run did not reach gameplay. |
| `flutter build apk --debug` | Passed. `build/app/outputs/flutter-apk/app-debug.apk` passed `apksigner verify`. The standalone APK installed and launched on the emulator with Wi-Fi and mobile data disabled. |
| `flutter run -d chrome` | Launched successfully. The browser rendered the level selector with saved progress and the unavailable Level 2 status. |

### Screenshots

- [Fresh-install level selection on Android](evidence/week5/android-level-selection.png)
- [Landscape maze, HUD, and directional controls on Android](evidence/week5/android-level-one.png)
- [Khmer word matching on Android](evidence/week5/android-khmer-puzzle.png)
- [Level selection with an earned Level 2 unlock in Chrome](evidence/week5/chrome-level-progress.png)

Levels 2–5 still need playable mazes. The physical touchscreen remains unverified.
