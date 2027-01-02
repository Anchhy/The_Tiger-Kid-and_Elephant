# Levels 1–5 Configuration Validation Report

**Date:** 2027-01-02
**Scope:** Full validation of all five shipped maze configurations (`level_01` through `level_05`)

---

## 1. Executive Summary

All five campaign maze configurations (`assets/data/mazes/level_01.json` through `assets/data/mazes/level_05.json`) are registered in [`mazeLevelAssets`](../lib/features/gameplay/config/maze_level_loader.dart) and pass static analysis, frozen schema contract checks, geometry/patrol/reachability validation (`LevelConfig.validateMaze()`), gameplay mechanics tests, and offline Khmer puzzle preparation (`MazeLevelLoader.loadPlayable()`).

* **`flutter analyze`:** No issues found.
* **Validation test suites (10 files):** **99 / 99 tests passed.**

---

## 2. Per-Level Validation Matrix

| Level | Name (EN / KM) | Config File | Grid | Kid Spawn | Goal | Gates | Tigers | `validateMaze()` & Loader | Safe Alcoves Reachable | `D` Reachable | `visualCueAsset` Paths |
| :---: | :--- | :--- | :---: | :---: | :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| **1** | Village Trail (`ផ្លូវលំក្នុងភូមិ`) | [`level_01.json`](../assets/data/mazes/level_01.json) | 9×9 | `(1, 1)` | `(7, 4)` | 3 | 1 (`T1_VILLAGE`) | Pass | 2 / 2 | Yes | Legacy `cues/cue_*.png` *(unused at runtime)* |
| **2** | River Crossing (`ឆ្លងទន្លេ`) | [`level_02.json`](../assets/data/mazes/level_02.json) | 9×9 | `(1, 1)` | `(7, 7)` | 3 | 1 (`T2_RIVER`) | Pass | 3 / 3 | Yes | Legacy `cues/cue_*.png` *(unused at runtime)* |
| **3** | Jungle Trail (`ផ្លូវព្រៃ`) | [`level_03.json`](../assets/data/mazes/level_03.json) | 9×9 | `(1, 1)` | `(7, 7)` | 3 | 1 (`T3_JUNGLE`) | Pass | 2 / 3 *(`(7, 1)` walled off)* | Yes | Legacy `cues/cue_*.png` *(unused at runtime)* |
| **4** | Ancient Temple (`ប្រាសាទបុរាណ`) | [`level_04.json`](../assets/data/mazes/level_04.json) | 9×9 | `(1, 1)` | `(7, 7)` | 3 | 2 (`T4_COURTYARD`, `T4_SANCTUM`) | Pass | 4 / 4 | Yes | 3 / 3 verified on disk |
| **5** | Elephant Sanctuary (`ជម្រកដំរី`) | [`level_05.json`](../assets/data/mazes/level_05.json) | 9×9 | `(1, 7)` | `(7, 7)` | 3 | 2 (`T5_HALL`, `T5_SANCTUM`) | Pass | 4 / 4 | Yes | 3 / 3 verified on disk |

---

## 3. Detailed Checks Verified

### A. Frozen Schema & Geometry Contracts
* **Closed perimeters & markers:** Every level enforces a 9×9 `#` perimeter with unique `K`, `E`, `T`, and `G1`–`G3` markers matching JSON coordinates.
* **Frozen JSON keys & round-trip:** Verified by [`gameplay_contract_test.dart`](../test/features/gameplay/gameplay_contract_test.dart) and [`maze_level_loader_test.dart`](../test/features/gameplay/config/maze_level_loader_test.dart) across all 5 files.
* **Sequential solvability:** `G1` → `G2` → `G3` → `E` reachability and disjoint `tilesToReveal` passes `LevelConfig.validateMaze()` for all 5 levels.

### B. Tiger Patrols & Fairness Rules
* **Valid patrol corridors:** Every patrol leg across all 7 Tigers (`T1_VILLAGE`, `T2_RIVER`, `T3_JUNGLE`, `T4_COURTYARD`, `T4_SANCTUM`, `T5_HALL`, `T5_SANCTUM`) is orthogonal, open, and clear of locked tiles and safe cells.
* **Puzzle pause invariant:** All shipped Tigers enforce `puzzleTimeSpeedMultiplier: 0.0`.
* **Chase fairness cap:** [`TigerDifficulty`](../lib/features/gameplay/ai/tiger_difficulty.dart) caps effective chase speed at `95%` of Kid walk speed (`161.5` px/s vs. `170` px/s) on Levels 3–5, verified in mechanics tests.

### C. Offline Khmer Puzzle & Curriculum Integrity
* **Offline preparation:** All 5 levels load cleanly through `MazeLevelLoader.loadPlayable()` with verified Khmer vocabulary from [`khmer_vocabulary.json`](../assets/data/khmer_vocabulary.json).
* **Non-repeating progression:** [`non_repeating_questions_test.dart`](../test/features/khmer_puzzle/integration/non_repeating_questions_test.dart) confirms 24 distinct, non-repeating words served across all 15 checkpoints (`level_01`–`level_05`, `G1`–`G3`).

---

## 4. Automated Test Execution Results

| Test Suite | Scope | Status |
| :--- | :--- | :---: |
| [`test/features/gameplay/config/level_config_test.dart`](../test/features/gameplay/config/level_config_test.dart) | Grid typing & validation for Levels 1–5 | Passed |
| [`test/features/gameplay/config/maze_level_loader_test.dart`](../test/features/gameplay/config/maze_level_loader_test.dart) | Loader caching, parsing, and patrol checks | Passed |
| [`test/features/gameplay/gameplay_contract_test.dart`](../test/features/gameplay/gameplay_contract_test.dart) | Frozen keys, round-trip, `puzzleTimeSpeedMultiplier == 0` | Passed |
| [`test/features/gameplay/level_rules_test.dart`](../test/features/gameplay/level_rules_test.dart) | Win/lose/retry/gate rules across all shipped levels | Passed |
| [`test/features/gameplay/level_two_mechanics_test.dart`](../test/features/gameplay/level_two_mechanics_test.dart) | Level 2 river patrols, alcoves, and chase | Passed |
| [`test/features/gameplay/level_three_mechanics_test.dart`](../test/features/gameplay/level_three_mechanics_test.dart) | Level 3 jungle sight radius, alcoves, and progression | Passed |
| [`test/features/gameplay/level_four_mechanics_test.dart`](../test/features/gameplay/level_four_mechanics_test.dart) | Level 4 dual-Tiger courtyard/sanctum mechanics | Passed |
| [`test/features/gameplay/level_five_mechanics_test.dart`](../test/features/gameplay/level_five_mechanics_test.dart) | Level 5 dual-Tiger sanctuary mechanics & retry | Passed |
| [`test/features/khmer_puzzle/integration/checkpoint_assignments_test.dart`](../test/features/khmer_puzzle/integration/checkpoint_assignments_test.dart) | Curated gate alignment & UI layout for Levels 1–5 | Passed |
| [`test/features/khmer_puzzle/integration/non_repeating_questions_test.dart`](../test/features/khmer_puzzle/integration/non_repeating_questions_test.dart) | Non-repeating vocabulary across Levels 1–5 | Passed |

**Total:** 99 / 99 tests passed, `flutter analyze` clean (0 issues).

---

## 5. Non-Blocking Findings

1. **Level 3 Unreachable Safe Alcove:** In [`level_03.json`](../assets/data/mazes/level_03.json), safe alcove `(7, 1)` is surrounded by `#` walls and cannot be entered from `kidSpawn` (previously noted in [`gameplay-freeze.md`](gameplay-freeze.md)). All safe alcoves in Levels 1, 2, 4, and 5 are reachable.
2. **Legacy `visualCueAsset` Paths in Levels 1–3:** The `assets/images/cues/cue_*.png` paths in Levels 1–3 do not exist on disk. Gameplay is unaffected because puzzle screens load verified imagery from `assets/data/khmer_vocabulary.json`; Levels 4 and 5 already point directly to existing files in `assets/images/vocabulary/`.
