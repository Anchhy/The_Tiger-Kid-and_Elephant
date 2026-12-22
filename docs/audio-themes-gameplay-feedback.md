# Sound, maze themes and gameplay feedback

ET ANCHHY · 21 December 2026 · Branch `anchhy`

## Try it

1. On Home, use **សំឡេងបើក** or **សំឡេងបិទ** to change sound. The speaker in the gameplay HUD uses the same preference.
2. Tap **ចាប់ផ្ដើមលេង**. The regular cards still follow campaign locks and saved progress.
3. Below the cards, try **កម្រិតទី៣ • ព្រៃឈើ** or **កម្រិតទី៤ • ប្រាសាទបុរាណ**. Both buttons run Village Trail with a different appearance. These previews do not write the last played level, scores, completions or unlocks.
4. Walk right to open the first gate. Match a word to a wrong definition, then solve all pairs and return to the maze. The score changes after the game accepts the completed gate.

## Offline sound

The app owns one `GameAudio` service. `AudioScope` makes it available to routes and dialogs. The Home and HUD controls listen to that service. `SharedPreferencesAsync` stores a Boolean under `sound_muted`, separate from `player_progress`. The default is sound on. Serial writes keep the last tap authoritative. Muting stops the active sample and invalidates queued cues. If saving fails, the in-memory setting still applies for this session.

`FlameEffects` uses the Flame Audio cache and a reusable low-latency player per sample. Playback replaces the previous cue. No gameplay code waits for sound. Position polling is off because these short effects never display a timeline. Missing samples and playback failures are isolated and logged. App disposal releases the players. Tests can substitute an `EffectPlayer` without using speakers.

| Event | File under `assets/audio/` | Trigger |
| --- | --- | --- |
| Button | `ui/click_001.ogg` | Back, pause, resume, locked card, Home, puzzle close, unmute and save retry. Repeated taps within 90 ms coalesce. |
| Start | `game/start.wav` | Play from Home |
| Level selection | `rpg/bookOpen.ogg` | Successful maze load |
| Correct | `game/correct.wav` | Validated correct submission or matched pair |
| Incorrect | `game/incorrect.wav` | Validated wrong submission |
| Completion and reward | `game/complete.wav` | The maze accepts a new gate and increments the cleared count |
| Victory | `game/victory.wav` | The Kid reaches the Elephant after all gates |
| Damage and Game Over | `game/capture.wav` | A single falling phrase for the Tiger taking the only maze life |
| Retry or replay | `ui/back_001.ogg` | Restart action on the result dialog |

Three Kenney samples reuse the existing CC0 licenses in the UI and RPG folders. The six new WAV files are original synthesized notes with short envelopes, mono 24 kHz, 16-bit PCM. No downloaded sounds or network calls are needed. The campaign has no separate collectible pickup event.

## Rendering and rules

`LevelTheme.forLevel` maps `level_03` to Jungle and `level_04` to Temple. Levels 1, 2, 5 and unknown IDs retain the original classic colors. The fallback palette never makes an unavailable level playable. The preview passes a visual override to `VillageTrailGame` and uses Level 1 for every gameplay decision.

- **Jungle** uses green palm fronds, scattered buds, a pale forest path and green parchment.
- **Temple** uses warm sandstone courses, recessed rosettes, inset courtyard tiles and amber parchment.
- Both highlight the Elephant with a gold ring. The existing Kid, Tiger, Elephant, stele, temple background and Noto Sans Khmer fonts are reused. The puzzle route applies the theme through the existing Angkor theme extension.
- `MazeScenery` draws the typed grid into a single cached image behind the sprites. It releases that image on removal or game disposal. Locked paths are still separate components. The same wall runs, safe cells, patrol logic, gate validation and goal detector serve all appearances.

Only Levels 1 and 2 have registered maze files and checkpoint assignments in this checkout. Levels 3 and 4 each still need their own validated maze, gate assignments, registration in the loader and end-to-end campaign verification. Preview buttons disappear as the corresponding mazes become available. No visual assets are outstanding.

## Feedback

Puzzle submissions keep the existing validator, retry limits, match highlighting and error shake. The feedback icon and reward summary animate on new results. The HUD animates changed scores. Only the cleared-gate notifier triggers the reward sound. Duplicate, invalid and failed rounds cannot award a gate.

Tiger capture freezes the attempt, drops held movement, sets life to zero and flashes the board for 300 ms. The result art fades in for Game Over and pops in for Victory. The next unlock appears only after a successful first unlock save. Retry constructs a fresh attempt. Home and level cards reuse the existing tactile press animation. The new entrance effects respect reduced motion and do not gate input.

## Files changed

| Area | Created | Modified |
| --- | --- | --- |
| Audio | `lib/services/game_audio.dart`, `lib/ui/sound_toggle.dart`, six WAV files listed above in `assets/audio/game/` | `lib/main.dart`, `pubspec.yaml`, `pubspec.lock` |
| Flame | `lib/features/gameplay/level_theme.dart`, `lib/features/gameplay/components/maze_scenery.dart` | `lib/features/gameplay/level_game_factory.dart` |
| Screens | | `lib/screens/home_screen.dart`, `level_selection_screen.dart`, `game_screen.dart` |
| UI | `lib/ui/feedback_pop.dart` | `lib/ui/game_theme.dart`, `gameplay_hud.dart`, `level_result_dialog.dart` |
| Khmer puzzles | | Under `lib/features/khmer_puzzle/`, `screens/khmer_puzzle_screen.dart` and `widgets/{puzzle_feedback_banner,picture_matching_widget,word_matching_widget,syllable_ordering_widget}.dart` |
| Plugin registration | | Flutter-generated `generated_plugin_registrant.cc` and `generated_plugins.cmake` in both `linux/flutter/` and `windows/flutter/`, plus `macos/Flutter/GeneratedPluginRegistrant.swift` |
| Tests | `test/services/game_audio_test.dart`, `test/services/recording_effects.dart` | `test/widget_test.dart`, `test/features/khmer_puzzle/integration/word_matching_integration_test.dart`, `integration_test/level_one_test.dart` |
| Documentation | `docs/audio-themes-gameplay-feedback.md` and five screenshots under `docs/evidence/audio-themes/` | |

## Test summary

| Check | Result | Evidence |
| --- | --- | --- |
| `flutter pub get` | Passed | Flame Audio 2.12.2 resolved with the existing Flutter 3.50.0 project |
| `dart format --output=none --set-exit-if-changed .` | Passed | 134 Dart files checked, zero changes |
| `flutter analyze` | Passed | No issues found |
| `flutter test` | Passed | 380 unit and widget tests, including fake playback, preference reload, failed sample loading, duplicate outcomes, Retry and preview collisions |
| `flutter devices` | Checked | Android 17 API 37 emulator selected for the new build. No tests ran on the physical phone for this change. |
| `flutter test --no-uninstall -d emulator-5562 --reporter expanded integration_test/level_one_test.dart` | Passed | 2 tests in 77 seconds with airplane mode enabled and no default network |
| Preview and audio test | Passed | All nine samples prepared on Android. The muted Jungle preview sent no playback calls. The unmuted Temple preview played one wrong answer, three correct pairs and one reward. Both checked HUD, wall collision, moving Tiger, puzzle palette, gate score and unchanged campaign progress. |
| Campaign test | Passed | Touch-driven Village Trail and River Crossing, real gates, Tiger capture, zero lives, Retry, Home, victory, progress reload and the unavailable Level 3 message |
| `flutter build apk --debug` | Passed | Standalone debug APK built, v2 signature verified, all nine samples bundled |
| Cold restart | Passed | Muted on Home, force-stopped the package, relaunched with a new process and observed the muted label and speaker. Unmuted and opened both previews. |
| Rendering sample | Observed | Android SurfaceFlinger reported 57.5 FPS classic, 61.6 Jungle and 61.2 Temple over separate three-second samples at spawn with a moving Tiger. |

The short frame samples are from a 1600 × 720 debug emulator with software rendering. They do not establish physical-device performance or long-session memory behavior. The Android integration test observes successful playback calls. The emulator ran with host audio disabled, so volume and sound quality still need a listening check.

During development, one emulator run stopped early and another hit a SwiftShader graphics crash. The emulator also logged color-buffer errors. The successful test run finished both tests and teardown. No visible corruption or overflow appeared in the reviewed screens. Disabling the audio position updater removed unnecessary idle frame scheduling. The touch test now waits for route transitions as well as sprite mounting because cached sprites can appear before the controls reach their final positions.

## Android screen evidence

These are resized emulator screenshots from the standalone debug build. The previews use Level 1 geometry.

| Jungle preview | Temple preview |
| --- | --- |
| ![Jungle preview](evidence/audio-themes/jungle.png) | ![Temple preview](evidence/audio-themes/temple.png) |
| **Mute after cold restart** | **Temple puzzle** |
| ![Muted Home](evidence/audio-themes/muted-restart.png) | ![Khmer word matching](evidence/audio-themes/temple-puzzle.png) |

![Level cards and the separate preview buttons](evidence/audio-themes/levels.png)
