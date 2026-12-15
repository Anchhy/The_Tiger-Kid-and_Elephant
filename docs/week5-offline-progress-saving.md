# Week 5 offline player progress saving

ET ANCHHY · The Tiger, Kid, and Elephant · December 15–17, 2026

## Save format and storage

The game stores one versioned JSON record under `player_progress` using the existing `SharedPreferencesAsync` dependency and its Android DataStore Preferences backend. Reads and writes use local device storage. [Shared preferences documentation](https://pub.dev/packages/shared_preferences)

```json
{
  "version": 1,
  "completedLevels": ["level_01"],
  "lastPlayedLevel": "level_01",
  "bestScores": {"level_01": 300}
}
```

The example represents a Level 1 victory with a puzzle score of 300. The model derives the highest unlocked level from consecutive completed IDs in the campaign catalog. A fresh install starts with Level 1 available, an empty completion list, and an empty score map. A completed run supplies its existing aggregate puzzle score when available. The best recorded score for that level can only increase.

The service reads the previous `highest_completed_level` integer alongside the current record. A valid legacy value preserves the corresponding completed level IDs, and subsequent updates write the full history to the new key. The old key stays available for recovery. Missing or malformed data falls back to valid legacy progress or fresh defaults. Within a readable record, the model validates the completion sequence, last played ID, and scores. A newer schema is preserved and the selector shows its load retry state.

Each update reads the latest record and waits for the local write. The app shares one write queue for victories and last played updates. A failed write reports the error to its caller and leaves the queue ready for a retry.

## Gameplay and Level Selection

In Village Trail, the player must solve all three Khmer gates and reach the Elephant to win. The existing Flame outcome reaches the Flutter Game Screen, which handles it once per attempt and saves the level ID and final puzzle score. The existing Victory dialog shows the save state, pauses navigation while the write is pending, and offers a retry after a write failure. Game Over and Retry preserve saved achievements.

Level Selection reads the saved record when it opens and refreshes after gameplay returns. It shows a loading indicator during the read and displays locked, playable, completed, and unlocked-but-unavailable statuses. Each win unlocks the next catalog entry through Level 5. Completing Level 5 leaves the unlock at Level 5. Completed playable levels can be replayed.

## Files changed

| File | Purpose |
| --- | --- |
| `lib/models/player_progress.dart` | Progress fields, validation, legacy recovery, scoring, and progression rules |
| `lib/services/level_progress.dart` | Local reads, versioned writes, and save ordering |
| `lib/screens/game_screen.dart` | Saves the real victory and its existing puzzle score |
| `lib/screens/level_selection_screen.dart` | Loading, refreshed progress, playability, and last played updates |
| `lib/ui/level_result_dialog.dart` | Save status, navigation during writes, and retry |
| `test/models/player_progress_test.dart` | Fresh state, campaign limits, replays, best scores, and invalid IDs |
| `test/services/level_progress_test.dart` | Reopen, legacy recovery, corrupt data, concurrency, and write failures |
| `test/widget_test.dart` | Injected victory and loss events, single result dialog, save retry, loading, and selector refresh |
| `integration_test/level_one_test.dart` | Real Flame gameplay with touch controls and native storage |
| `docs/week5-offline-progress-saving.md` | Implementation and verification |

## Verification on December 15, 2026

| Check | Result |
| --- | --- |
| `flutter pub get` | Passed. Resolved the existing dependencies. |
| `dart format --output=none --set-exit-if-changed .` | Passed. Checked 114 Dart files with zero changes. |
| `flutter analyze` | Passed. No issues found. |
| `flutter test` | Passed. 306 unit and widget tests, including 19 across the progress model, storage, and app widget test files. |
| `flutter devices` | Detected Android 17 API 37 (`emulator-5556`), Linux, and Chrome. |
| `flutter test -d emulator-5556 integration_test/level_one_test.dart` | Passed on Android with Wi-Fi and mobile data disabled and no default network. Real touch input cleared three Khmer gates and reached the Elephant. The test confirmed the saved Level 1 victory and Level 2 unlock, then exercised Replay, Tiger capture, Retry, and the refreshed selector. |
| Android restart and replay | Two consecutive integration runs passed with `--no-uninstall`. A process force-stop separated the runs. The on-device record was byte-for-byte identical after the second full win, replay, and Game Over. |
| `flutter build apk --debug` | Passed. The standalone `build/app/outputs/flutter-apk/app-debug.apk` passed `apksigner verify`. |
| Standalone debug APK | Installed over the test build with app data intact. After force-stop and cold launch under a new Android process ID, the selector still showed Level 1 completed, Level 2 unlocked, and Levels 3–5 locked. The completed Level 1 could be opened again while offline. |

The model and storage tests use isolated data. The app widget tests inject outcomes into the Flame event stream. The Android integration test drives the real game and uses the installed app's DataStore Preferences. The first Android run saved Level 1 with a best score of 300.

## Remaining dependency

Level 1 is the only playable maze on this branch. Model tests exercise the full five-level sequence. End-to-end progression beyond the earned Level 2 unlock depends on playable implementations for Levels 2–5.
