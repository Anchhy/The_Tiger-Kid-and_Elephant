# Essential M4 UI takeover, Weeks 1–4

ET ANCHHY integrated the UI on the existing Flutter app. Play opens the five-level
selector. Village Trail uses NOY CHHANUN’s 9 × 9 grid, RIN NAIRITH’s Flame
movement, collision, Tiger and Elephant components, and SEK THORN’s Khmer
puzzle loader, answer validation and integration adapter.

## Original M4 tasks

| # | Original task | Responsible member | Status | Evidence and dependencies |
| --- | --- | --- | --- | --- |
| 1 | Load local puzzle questions and validate answers | SEK THORN | Superseded | The original task is covered by the existing `KhmerVocabularyLoader`, `PuzzleValidationService` and `PuzzleIntegrationAdapter`. Integration tests use the actual bundled JSON and exercise correct answers, incorrect answers and exhausted attempts. |
| 2 | Design Home Screen and Level Selection Screen | ET ANCHHY | Completed | The title and Play action use the existing temple art and character sprites. Widget tests cover Play and Back. |
| 3 | Design Gameplay Screen and UI Style Guide | ET ANCHHY | Completed | [UI style guide](ui-style-guide.md), shared app theme, safe-area gameplay layout and Angkor puzzle styling. The screenshots use the checked-in design references. |
| 4 | Finalize Home and Level Selection Designs | ET ANCHHY | Completed | Responsive selector shows one playable level and four locked levels. Level 1 displays the configured English and Khmer Village Trail names. |
| 5 | Implement Flutter Level Selection UI | ET ANCHHY | Completed | The selected ID `level_01` reaches Flame. Back, Home, Replay and Retry have widget or device coverage. Levels 2–5 depend on future levels and real progress rules. |
| 6 | Develop Gameplay UI Controls and Style Guide | ET ANCHHY | Completed | The four 48 dp controls feed Nairith’s movement state. Input clears on release, cancel, puzzle, outcome, focus loss and disposal. The controls sit outside the maze. |
| 7 | Implement Gameplay HUD Interface | ET ANCHHY | Completed | The HUD displays the actual solved-gate count and updates through the game’s value notifier. All three gates, counter reset and disposal are covered. |
| 8 | Prepare Character Sprites and Animations | ET ANCHHY and NOY CHHANUN | Completed for the playable build | Reused the bundled transparent Kid poses, Tiger walk/chase frames and Elephant goal sprite. Sprite orientation and movement are exercised by the existing gameplay suite. The Elephant uses its standing pose. |
| 9 | Improve Khmer Typography and UI Layout | ET ANCHHY and SEK THORN | Completed | Bundled the licensed Noto Sans Khmer fallback and kept Thorn’s vocabulary. Tests lay out long real Khmer labels at 160% text scale in portrait and landscape. |
| 10 | Implement Victory Screen Design | ET ANCHHY and RIN NAIRITH | Completed | The real Elephant goal event opens one Victory overlay. Replay starts a fresh attempt and Home returns to the title. Later-level navigation depends on playable levels and unlock rules. |
| 11 | Implement Game Over Screen Design | ET ANCHHY and RIN NAIRITH | Completed | Actual overlap with the Tiger opens one Game Over overlay. Retry restores spawn, input and gate state. Home exits the gameplay routes. |
| 12 | Polish Level 1 Gameplay Interface | ET ANCHHY | Completed for this phase | Three puzzle gates reveal walkable segments, modal input stays clear, and the game supports dismissal, retry and both outcomes. A widget test walks the complete maze with the Tiger patrol held still and verifies the real gate and goal events. The device test uses the touch controls for the first gate and places the Kid at later positions to verify the real detectors. |

## Implementation notes

- `lib/main.dart`, `lib/screens/` and `lib/ui/` implement the app theme, assets,
  menu layouts, touch controls, HUD and result actions.
- `lib/features/gameplay/level_game_factory.dart` joins the existing maze
  configuration, gameplay session and puzzle adapter. The changes in
  `input/`, `movement/` and `session/` attach actors to the fixed camera scene
  and accept touch input through the established movement state.
- `pubspec.yaml`, `assets/fonts/` and the existing Angkor puzzle theme package
  the Khmer font for offline use. Its SIL Open Font License is included.
- `test/widget_test.dart`, `test/features/gameplay/level_integration_test.dart`
  and `integration_test/level_one_test.dart` cover navigation, touch movement,
  layout, gate state, results and retry.
- Eighteen files already differed from the pinned Dart formatter. A separate
  formatting commit applies the required CI style to those files.

## Local verification

| Command | Result |
| --- | --- |
| `flutter pub get` | Resolved dependencies with the existing lockfile. |
| `flutter pub get --enforce-lockfile` | Passed in a clean export of the staged files. |
| `dart format --output=none --set-exit-if-changed .` | Passed in that export. |
| `flutter analyze` | Passed with zero issues. |
| `flutter test` | 268 unit and widget tests passed. |
| `flutter devices` | Detected Chrome, Linux and the Android API 37 emulator. |
| `flutter run -d chrome --web-hostname 127.0.0.1 --web-port 7631` | Launched the app and opened the menus and Khmer Word Matching on Chrome. |
| `flutter test --no-pub -d emulator-5556 --reporter expanded integration_test` | Built and installed the debug APK. The landscape test passed on Android API 37, covering the first gate with touch controls, all three puzzle routes, both outcomes, Replay, Retry and Home. |

## Evidence

- [Home captured in Chrome](evidence/m4/chrome-home.png)
- [Khmer Word Matching captured in Chrome](evidence/m4/chrome-word-matching.png)

The linked Figma file returned HTTP 403 in this workspace. The visual reference
was the four mockups in `assets/images/mockups/` and the existing Angkor theme.

## Remaining design and content work

- **NOY CHHANUN and ET ANCHHY** can review the Figma frames once they are
  accessible and compare them with the shipped UI. Village Trail renders clear
  grid walls and locked paths for this phase.
- **SEK THORN and NOY CHHANUN** can align the gate-specific lesson plan with the
  approved vocabulary. The playable gates use the existing family, food and
  animal word-matching categories. The configured hand lesson has no standalone
  item in the current vocabulary.
- **Team** owns Levels 2–5 and saved progression. The HUD omits maze-level
  score, lives and reward stars while those game rules are undefined.

## Teacher task tracker

1. Reused Thorn’s local Khmer JSON loader, answer validator and puzzle adapter.
2. Updated the Home screen and connected Play to the level selector.
3. Documented the shared Angkor UI, spacing, controls and Khmer typography.
4. Finished the responsive five-level selector with locked-state indicators.
5. Verified level ID, Back, Home, Replay and Retry navigation.
6. Integrated hold-to-move Flutter controls with Nairith’s Flame movement.
7. Added the live solved-gates HUD and verified progress and reset.
8. Reused and verified the bundled Kid, Tiger and Elephant sprites.
9. Bundled Khmer fonts and tested long labels at enlarged text sizes.
10. Connected the real Elephant goal event to Victory, Replay and Home.
11. Connected actual Tiger capture to Game Over, Retry and Home.
12. Verified the three-gate Level 1 flow, puzzle feedback and both outcomes.
