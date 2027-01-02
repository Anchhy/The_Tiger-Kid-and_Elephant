# Week 8 Android and UI quality review

The local branch `feature/online-level-updates` includes the team changes through
`21ee155`. Git ancestry confirms the maze work in `a88b488`, campaign checks in
`576501e`, puzzle fixes in `237bea2` and prior UI integration in `6fc7830`.
The online level update work remains in the working tree.

## Changes and coverage

| Area | What to check |
| --- | --- |
| Screen layout | The level grid uses the available width and text size. The update message and download button occupy separate rows. Pause respects system insets. The maze stays square with a separate control area. |
| Touch access | Hold and release directions, cancel a press, pause, switch sides on themed levels and activate a labelled direction through accessibility semantics. Wait has a full 48 dp target even on compact screens. |
| Credits | Open the Home information button. Expand the artist notices offline. The [register](../knowledge/khmer/ATTRIBUTION.md) links to the bundled credits. |
| Team integration | Levels 4 and 5 ship in the APK. The download-only Level 4 test supplies a three-level installation explicitly. Production still loads all five mazes. |
| Android | The offline integration run uses a blank Supabase endpoint. The release manifest includes internet access for optional level checks. Live publishing and downloading are outside this offline test. |
| CI | [GitHub run 52935694484](https://github.com/Anchhy/The_Tiger-Kid-and_Elephant/actions/runs/52935694484) passed verification and Android integration for `21ee155`. The local workflow also builds a release APK and compares 17 bundled files against the checkout. Those changes have not run on GitHub. |

## Reproduction

Use Flutter 3.50.0 and Dart 3.14.0. Run the [README checks](../README.md#tests-and-github-actions)
from the project root. Use an emulator with a fresh app profile for campaign tests
because they play through levels and save progress.

The [responsive tests](../test/ui/responsive_campaign_test.dart) use 200% text,
24 dp top and 16 dp bottom insets for gameplay. They check all five mazes at
320 × 480, 568 × 320, 480 × 280, 480 × 260 and 800 × 1280 logical pixels.
They assert board aspect ratio, control separation, Android tap target size
and one-step accessibility movement. Home, offline credits and the locked
last card are also exercised at 320 × 480.

## Local checks on 2 January 2027

- Dependency resolution with the lockfile enforced passed. All 165 Dart files
  passed formatting, analysis reported no issues and 500 unit and widget tests passed.
- Test feedback caught an outdated test fixture for the bundled fourth maze,
  a 45.2 dp Wait target and a 43.4 dp direction target in the short landscape
  layout. The corrected tests include the 480 × 260 case.
- Android integration waits for the puzzle transition before using the controls
  and checks Khmer text inside the puzzle route. The maze behind it has an
  intentionally bilingual header.
- Run `flutter build apk --release` with normal dependency resolution. Skipping
  that step after integration tests left a test-only plugin in the generated
  Android registrant and broke Java compilation.

## Android API 37 emulator

All three [integration tests](../integration_test/level_one_test.dart) passed
on a temporary Medium Phone emulator at 720 × 1600 pixels and 280 dpi.
The earlier run timed out on movement. The final run used a smaller render
surface and completed in 88 seconds.

| Test | Result |
| --- | --- |
| Native sound and mute | All cues prepared. Muting persisted. Level 1 puzzle feedback and re-enabling audio passed. |
| Level 1 and 2 campaign | Touch, pause, retry, victory, loss, unlocks and saved progress passed. [Level 2 screenshot](evidence/week8/android-level-2.png) |
| Credits and later levels | The icon notice opened offline. An in-memory unlocked profile opened Levels 3–5. Pause and resume passed on each. The player moved in Level 3 and opened then dismissed the first puzzle in Levels 4 and 5. Neither dismissal awarded a gate. |

Physical handset testing, speaker quality, a manual TalkBack walkthrough and
complete Android playthroughs of Levels 3–5 remain unverified.

## Release APK

The release build produced `build/app/outputs/flutter-apk/app-release.apk`
(79,858,783 bytes, version 1.0.0+1). Android verified the v2 signature with
the project's debug certificate. This is a test build. Store publication
requires production signing.

The archive passed CRC checks and all 17 files in
[the APK verification script](../tool/verify_android_apk.py) matched the checkout.
The APK installed on the emulator and cold-started in airplane mode with Wi-Fi
disabled. Its installed SHA-256 matched the build.

```text
2729aee25dad1c2552ae338a5e6773eac8ebcd68f85f8f82c262ce2878352c89
```

The following screenshots were captured from the installed release APK.
The Home controls and credit notices were readable, all five cards were visible
with only Level 1 unlocked, and rotating the maze kept the board separate from
the controls. Holding Right opened the first Khmer matching puzzle offline.

[Home](evidence/week8/release-home.png) ·
[Credits](evidence/week8/release-credits.png) ·
[Level selection](evidence/week8/release-levels.png) ·
[Landscape maze](evidence/week8/release-landscape.png) ·
[First puzzle](evidence/week8/release-puzzle.png)
