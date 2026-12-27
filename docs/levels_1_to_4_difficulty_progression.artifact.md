# Levels 1–4 Educational Content & Difficulty Progression Review

**Date:** 2026-12-27
**Scope:** Levels 1–4 (`level_01` through `level_04`) and Level 5 (`level_05`) readiness

---

## 1. Executive Summary

With **Level 4 ("Ancient Temple" / `ប្រាសាទបុរាណ`)** finalized in [`assets/data/mazes/level_04.json`](../assets/data/mazes/level_04.json) and registered in [`maze_level_loader.dart`](../lib/features/gameplay/config/maze_level_loader.dart), the campaign now spans four playable levels. Across Levels 1–4, physical threat scales smoothly from a single slow-patrolling village Tiger to two faster temple Tigers with a 3-tile alert radius—while keeping every chase escapable (`95%` fairness cap) and freezing Tigers during Khmer puzzles (`puzzleTimeSpeedMultiplier: 0.0`). On the educational side, puzzles progress from beginner word matching (Level 1) to medium short-word building and syllable ordering around nature/animals (Levels 2–3), and finally to a mixed-mode medium curriculum across daily life, food, and education vocabulary (Level 4).

---

## 2. Spatial & Tiger Threat Progression

All four levels share a 9×9 grid (`128` px/tile), `1` life per attempt, and `initialHintsAvailable: 2`. Kid walk speed is `170` px/s (`320` px/s sprint), and [`TigerDifficulty`](../lib/features/gameplay/ai/tiger_difficulty.dart) caps every Tiger's chase speed at `0.95 × 170 = 161.5` px/s (`fairChaseRatio = 0.95`) while enforcing `prowlSpeed <= chaseSpeed`.

| Level | Name (EN / KM) | Theme / Skin | Tigers | Prowl Pace | Chase Pace (Effective) | Alert Radius | Safe Alcoves | Onboarding |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **1** | Village Trail (`ផ្លូវលំក្នុងភូមិ`) | `classic` / `MazeSkin.hall` | 1 (`T1_VILLAGE`) | `1.2` s/tile (`106.7` px/s) | Default (`150` px/s) | `2` tiles (`256` px) | 2 | 4 steps (`highlightFirstMatchingPair: true` at G1) |
| **2** | River Crossing (`ឆ្លងទន្លេ`) | `classic` / `MazeSkin.lake` | 1 (`T2_RIVER`) | `0.9` s/tile (`142.2` px/s) | `0.8` s/tile (`160` px/s) | `2` tiles (`256` px) | 3 | 1 step |
| **3** | Jungle Trail (`ផ្លូវព្រៃ`) | `jungle` / `MazeSkin.temple` | 1 (`T3_JUNGLE`) | `0.8` s/tile (`160` px/s) | `0.7` s/tile (capped `161.5` px/s) | `3` tiles (`384` px) | 3 | 1 step |
| **4** | Ancient Temple (`ប្រាសាទបុរាណ`) | `temple` / no `MazeSkin` | 2 (`T4_COURTYARD`, `T4_SANCTUM`) | `0.8` s/tile (`160` px/s) | `0.7` s/tile (capped `161.5` px/s) | `3` tiles (`384` px) | 4 | 1 step |

### Key Threat Tuning Observations
- **Fairness preserved:** Even as Level 3 and Level 4 request `0.7` s/tile (`182.9` px/s), `TigerDifficulty` clamps chase speed to `161.5` px/s so a walking Kid (`170` px/s) can always pull away.
- **Dual-Tiger escalation in Level 4:** Rather than breaking the speed fairness cap, Level 4 raises navigational tension by dividing the temple into two patrol zones (`T4_COURTYARD` in `R3–R4, C2–C6` and `T4_SANCTUM` in `R6–R7, C2–C5`) with 4 reachable `safeWaitingAlcoves` (`(3,1)`, `(3,7)`, `(6,6)`, `(6,1)`).
- **Zero-stress puzzle solving:** Every shipped Tiger keeps `puzzleTimeSpeedMultiplier: 0.0`, freezing gameplay whenever a gate puzzle is open.

---

## 3. Educational Content & Pedagogical Progression

### A. Difficulty Tier Parameters ([`PuzzleDifficultyService`](../lib/features/khmer_puzzle/services/puzzle_difficulty_service.dart))

| Tier | Option Count | Matching Pairs | Max Attempts | Max Hints | Direct Clues | Eligible Vocab Tiers | Syllable Focus |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Easy** | 3 | 3 | 4 | 3 | Yes | `easy` | `maxSyllables: 2`, `preferSingleSyllable: true` |
| **Medium** | 4 | 4 | 3 | 2 | Yes | `easy`, `medium` | `maxSyllables: 2`, `preferSingleSyllable: false` |
| **Hard** *(L5 profile)* | 5 | 5 | 2 | 1 | No | `medium`, `hard` | `maxSyllables: 2`, `preferSingleSyllable: false` |

### B. Runtime Gate Curriculum (G1 → G2 → G3)

Gate requests are resolved by [`PlayableMaze`](../lib/features/gameplay/config/playable_maze.dart) using [`PuzzleDifficultyService`](../lib/features/khmer_puzzle/services/puzzle_difficulty_service.dart):

| Level | Gate | Puzzle Mode | Difficulty | Category | Target Vocabulary |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1** *(Village Trail)* | G1 | `wordMatching` *(PlayableMaze override)* | `easy` | `family` | Category pool |
| **1** | G2 | `wordMatching` *(PlayableMaze override)* | `easy` | `food` | Category pool |
| **1** | G3 | `wordMatching` *(PlayableMaze override)* | `easy` | `animals` | Category pool |
| **2** *(River Crossing)* | G1 | `shortWordBuilding` | `medium` | `animals` | `monkey` |
| **2** | G2 | `shortWordBuilding` | `medium` | `nature` | `star` |
| **2** | G3 | `syllableOrdering` | `medium` | `nature` | `forest` |
| **3** *(Jungle Trail)* | G1 | `shortWordBuilding` | `medium` | `nature` | `mountain` (`ភ្នំ`) |
| **3** | G2 | `shortWordBuilding` | `medium` | `nature` | `flower` |
| **3** | G3 | `syllableOrdering` | `medium` | `nature` | `rain` |
| **4** *(Ancient Temple)* | G1 | `pictureMatching` | `medium` | `daily_life` | `bicycle` (`កង់`) |
| **4** | G2 | `wordMatching` | `medium` | `food` | Category pool (`ផ្លែឈើ` in JSON) |
| **4** | G3 | `syllableOrdering` | `medium` | `education` | `book` (`សៀវភៅ`) |

### Pedagogical Highlights
- **Scaffolded mode introduction:** Level 1 focuses on recognition via `wordMatching` across familiar categories (`family`, `food`, `animals`). Levels 2–3 introduce active word construction (`shortWordBuilding`) and multi-syllable sequencing (`syllableOrdering`). Level 4 combines all three medium modes (`pictureMatching`, `wordMatching`, `syllableOrdering`) in a single run.
- **No repeated curated targets:** All assigned `targetVocabularyId` values across Levels 1–4 are distinct (`cow`/`ta` in `PuzzleDifficultyService` L1, `monkey`/`star`/`forest` in L2, `mountain`/`flower`/`rain` in L3, `bicycle`/`book` in L4), verified by [`checkpoint_assignments_test.dart`](../test/features/khmer_puzzle/integration/checkpoint_assignments_test.dart).

---

## 4. Noted Gaps & Next Steps

1. **Level 1–3 JSON vs. Runtime Metadata:**
   In [`level_01.json`](../assets/data/mazes/level_01.json), [`level_02.json`](../assets/data/mazes/level_02.json), and [`level_03.json`](../assets/data/mazes/level_03.json), several `puzzleGates` metadata fields (`formedWord`, `englishMeaning`) differ from the runtime `targetVocabularyId` assignments in `PuzzleDifficultyService` (and `PlayableMaze`'s `level_01` override). [`level_04.json`](../assets/data/mazes/level_04.json) aligns `G1` (`កង់` / `bicycle`) and `G3` (`សៀវភៅ` / `book`) directly with `PuzzleDifficultyService`.
2. **Level 3 Unreachable Safe Alcove:**
   As noted in [`gameplay-freeze.md`](gameplay-freeze.md), safe alcove `(7, 1)` in `level_03.json` is surrounded by walls (`#`). All 4 safe alcoves in `level_04.json` are reachable.
3. **Level 5 (`level_05`) Readiness:**
   `level_05` is already defined in [`level_config.dart`](../lib/features/gameplay/config/level_config.dart) and assigned `PuzzleDifficulty.hard` in `PuzzleDifficultyService` (`recommendedPuzzleTypes: [syllableOrdering, wordMatching, pictureMatching]`). Completing the campaign requires adding `assets/data/mazes/level_05.json`, registering it in `mazeLevelAssets`, and optionally adding curated `level_05` gate assignments.
