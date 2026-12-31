# M3 QA · Week 7 freeze

Run from `team_project` against `9325326` plus the M3 changes. Use the existing package resolution and `--no-pub` to keep the shared dependency files unchanged.

## Verification commands

| Command | Freeze check |
| --- | --- |
| `dart format --output=none --set-exit-if-changed lib/features/khmer_puzzle test/features/khmer_puzzle` | 79 Dart files, 0 formatting changes |
| `flutter analyze --no-pub` | 0 issues across the project |
| `flutter test --no-pub test/features/khmer_puzzle/` | 178 M3 tests in 29 files |
| `flutter test --no-pub` | 486 project tests including M3 |
| `git status --short --branch` | Only M3 service, test and knowledge files differ |
| `git diff --check` | No whitespace errors |

These counts cover automated Dart and Flutter tests. Device performance, visual identification by children and native-teacher approval remain outside this run.

## T121 · Regression evidence

The configuration, checkpoint and non-repetition files passed 36 tests together. The retry and reward files passed 13 tests together. The two groups overlap.

- The initial Level 2 profile returned easy while all three assignments were medium. Tests check resolved profiles, all four general modes, immutable assignments, both selectors, request JSON and actual maze gate order. Missing selectors, simultaneous selectors and all six gate or order lookups on `level_06` fail without profile fallback.
- Seed 0 originally returned `crown` and `lamp` with pending segmentation. After verification filtering alone, a tracked retry could fall back to easy `hand` and `boat`. The generator now restricts the verified campaign pool before shuffling and history fallback. All 16 seeds check the five expected IDs on standalone load, tracked load and tracked retry, alternating English and Khmer definitions.
- Seeds 0, 4, 121 and 123 each exercise the 15 curated gates and record all 24 distinct targets. The host loader also prepares all five shipped mazes offline. Levels 2–5 use the exact requests in the [M3 table](M3_FINAL_REPORT.md). Level 1 has separate host lessons.

## T122 · Content and Unicode

The dataset, answer accuracy and validator files passed 29 tests together. Coverage includes 65 records, 63 decoded PNGs, 21 formation banks, progressive clues, English aliases, Khmer-only definitions, intact Coeng clusters and exact review flags. See [validation counts](DATA_VALIDATION_REPORT.md) and the [linguistic review](VOCABULARY_ACCURACY_REVIEW.md). The historical 50-item research fixture is checked separately within this group.

## T123 · Frozen boundaries

- **Requests and prompts.** Every curated request survives a JSON round trip and `KhmerPuzzleScreen.fromRequest`. Presentation is the generated prompt. Public option IDs carry only position and side, option image paths are empty, and ordered answers stay out of the tile prompt. Khmer screens render all 15 assignments at 320 × 568 and 844 × 390.
- **Validation and rewards.** Wrong choices, invalid tiles, duplicate pairs, partial matches and repeated completions cannot grant a second award. The custom score callback runs exactly once for each of 15 solved gates. Terminal payloads round-trip with rewards. Older events without reward fields remain supported.
- **State.** Tests cover hint limits, one-time hint penalties, streak scoring, lives, pause and resume, duplicate submission guards, non-repeating sessions, game over and completion. Word Matching session counts use the same syllable verification flag as generation.
- **Host.** The project suite includes gameplay contracts, retries, campaign completion and save handling. The [integration contract](M3_INTEGRATION_CONTRACT.md) separates puzzle callbacks from host progression. Fault-injection tests can log simulated audio, maze and storage errors.
