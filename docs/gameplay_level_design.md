# Gameplay Level Design Documentation (Levels 1–5)

**Project:** The Tiger, Kid, and Elephant (`ខ្លា កុមារ និងដំរី`)  
**Date:** 2027-01-02  
**Status:** Complete 5-Level Campaign Design Reference

---

## 1. Core Design Philosophy & Shared Rules

All five campaign levels are data-driven JSON configurations loaded and validated through [`MazeLevelLoader`](../lib/features/gameplay/config/maze_level_loader.dart) and [`LevelConfig`](../lib/features/gameplay/config/level_config.dart) before Flame constructs the scene.

### Shared Gameplay Constants
| Parameter | Value | Source |
| :--- | :--- | :--- |
| **Grid Dimensions** | 9×9 tiles (`128` px/tile, closed `#` outer perimeter) | `level_01.json` – `level_05.json` |
| **Kid Movement** | Walk `170` px/s, Sprint `320` px/s, `30%` tile corner assist | [`MovementState`](../lib/features/gameplay/movement/movement_state.dart), [`VillageTrailGame`](../lib/features/gameplay/level_game_factory.dart) |
| **Lives & Retry** | `1` life per attempt; Retry resets Kid, Tigers, gates, and score | [`GameplaySession`](../lib/features/gameplay/session/gameplay_session.dart) |
| **Chase Fairness Cap** | `95%` of Kid walk speed (`161.5` px/s max); `prowlSpeed <= chaseSpeed` | [`TigerDifficulty`](../lib/features/gameplay/ai/tiger_difficulty.dart) |
| **Puzzle Safety** | `puzzleTimeSpeedMultiplier: 0.0` (engine pauses during puzzle overlays) | [`gameplay_contract_test.dart`](../test/features/gameplay/gameplay_contract_test.dart) |
| **Safe Cells** | `tutorialSafeZone` + `safeWaitingAlcoves` (walkable by Kid, solid wall to Tigers) | [`LevelConfig.safeCells`](../lib/features/gameplay/config/level_config.dart) |
| **Win Condition** | Solve all 3 gates (`G1` → `G2` → `G3`) and reach the Elephant (`E`) | [`VillageTrailGame`](../lib/features/gameplay/level_game_factory.dart) |
| **Star Rating** | 3 stars: `0` wrong & `0` hints; 2 stars: `<= 2` wrong & `<= 1` hint; else 1 star | [`LevelConfig.calculateStars`](../lib/features/gameplay/config/level_config.dart) |

### ASCII Grid Legend
* `#` — Impassable wall (hedge, river bank, jungle canopy, or stone wall)
* `.` — Open walkable corridor (or hidden path before its gate is solved)
* `K` — Kid spawn coordinate
* `E` — Elephant sanctuary goal
* `T` — Primary Tiger spawn coordinate *(additional Tigers spawn on open `.` tiles)*
* `G1`, `G2`, `G3` — Sequential Khmer word puzzle gates
* `D` — Dead-end minor branch bonus scroll coordinate

---

## 2. Campaign Progression Overview

| Level | ID | Name (EN / KM) | Theme / Skin | Tigers | Prowl Pace | Effective Chase | Alert Radius | Safe Alcoves | Puzzle Tier & Modes |
| :---: | :---: | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **1** | `level_01` | Village Trail (`ផ្លូវលំក្នុងភូមិ`) | `classic` / `MazeSkin.hall` | 1 | `1.2` s/tile (`106.7` px/s) | `150.0` px/s | `2` tiles | 2 | **Easy** · Word Matching (`family`, `food`, `animals`) |
| **2** | `level_02` | River Crossing (`ឆ្លងទន្លេ`) | `classic` / `MazeSkin.lake` | 1 | `0.9` s/tile (`142.2` px/s) | `160.0` px/s | `2` tiles | 3 | **Medium** · Short Word (×2), Syllable Ordering |
| **3** | `level_03` | Jungle Trail (`ផ្លូវព្រៃ`) | `jungle` / `MazeSkin.temple` | 1 | `0.8` s/tile (`160.0` px/s) | `161.5` px/s *(capped)* | `3` tiles | 3 | **Medium** · Short Word (×2), Syllable Ordering |
| **4** | `level_04` | Ancient Temple (`ប្រាសាទបុរាណ`) | `temple` / procedural sandstone | 2 | `0.8` s/tile (`160.0` px/s) | `161.5` px/s *(capped)* | `3` tiles | 4 | **Medium** · Picture, Word Matching, Syllable Ordering |
| **5** | `level_05` | Elephant Sanctuary (`ជម្រកដំរី`) | `classic` / classic HUD | 2 | `0.8` s/tile (`160.0` px/s) | `161.5` px/s *(capped)* | `3` tiles | 4 | **Hard** · Syllable Ordering, Word Matching, Picture |

---

## 3. Level-by-Level Design Breakdown

### Level 1 — Village Trail (`ផ្លូវលំក្នុងភូមិ`)
* **Asset:** [`assets/data/mazes/level_01.json`](../assets/data/mazes/level_01.json) · **Unlocked by default:** Yes
* **Design Goal:** Introduce movement, Khmer puzzle gates, Tiger patrol observation, and safe alcoves with a 4-step guided onboarding flow (`highlightFirstMatchingPair: true` at `G1`).

```text
# # # # # # # # #
# K . G1 . . . D #
# # # # # . # # #
# . . . . . # # #
# . # # . # # # #
# T . . . . G2 . #
# # # # # # # . #
# # # # E . G3 . #
# # # # # # # # #
```

* **Key Coordinates:** `K (1, 1)`, `E (7, 4)`, `D (1, 7)`
* **Safe Cells:** Tutorial `[(1, 1), (1, 2)]`; Alcoves `[(3, 5), (5, 5)]`
* **Tiger (`T1_VILLAGE`):** Spawn `(5, 1)`, loop `(5, 1) → (3, 1) → (3, 4) → (5, 4)`, prowl `1.2` s/tile, default chase (`150` px/s), alert `2` tiles.
* **Gates & Runtime Puzzles:**
  * `G1 (1, 3)` → reveals `(1, 4)–(1, 7), (2, 5)` · Runtime: `wordMatching` (`easy`, `family`)
  * `G2 (5, 6)` → reveals `(5, 7), (6, 7), (7, 7)` · Runtime: `wordMatching` (`easy`, `food`)
  * `G3 (7, 6)` → reveals `(7, 5), (7, 4)` · Runtime: `wordMatching` (`easy`, `animals`)

---

### Level 2 — River Crossing (`ឆ្លងទន្លេ`)
* **Asset:** [`assets/data/mazes/level_02.json`](../assets/data/mazes/level_02.json) · **Unlocked after:** Level 1 victory
* **Design Goal:** Increase Tiger patrol width and speed across a central river corridor, requiring players to time crossings between bank alcoves.

```text
# # # # # # # # #
# K . G1 # D # # #
# . # . # . # # #
# . . . . . . T #
# . # # # # # . #
# . . . . . . . #
# . # G2 . G3 # . #
# # # # # . . E #
# # # # # # # # #
```

* **Key Coordinates:** `K (1, 1)`, `E (7, 7)`, `D (1, 5)`
* **Safe Cells:** Tutorial `[(1, 1), (1, 2)]`; Alcoves `[(2, 1), (6, 1), (6, 7)]`
* **Tiger (`T2_RIVER`):** Spawn `(3, 7)`, loop `(3, 7) → (5, 7) → (5, 1) → (3, 1)`, prowl `0.9` s/tile, chase `0.8` s/tile (`160` px/s), alert `2` tiles.
* **Gates & Runtime Puzzles:**
  * `G1 (1, 3)` → reveals `(2, 3)` · Runtime: `shortWordBuilding` (`medium`, `animals`, target `monkey`)
  * `G2 (6, 3)` → reveals `(6, 4)` · Runtime: `shortWordBuilding` (`medium`, `nature`, target `star`)
  * `G3 (6, 5)` → reveals `(7, 5), (7, 6)` · Runtime: `syllableOrdering` (`medium`, `nature`, target `forest`)

---

### Level 3 — Jungle Trail (`ផ្លូវព្រៃ`)
* **Asset:** [`assets/data/mazes/level_03.json`](../assets/data/mazes/level_03.json) · **Unlocked after:** Level 2 victory
* **Design Goal:** Introduce a denser jungle theme (`LevelTheme.jungle`), widen Tiger alert radius to `3` tiles, and push patrol speed to `0.8` s/tile.

```text
# # # # # # # # #
# K . . . . . D #
# # # # # . # # #
# . G1 . . . . T #
# . # . . . . . #
# . . . G2 # # # #
# # # # . . G3 # #
# . . # # . . E #
# # # # # # # # #
```

* **Key Coordinates:** `K (1, 1)`, `E (7, 7)`, `D (1, 7)`
* **Safe Cells:** Tutorial `[(1, 1), (1, 2)]`; Alcoves `[(2, 5), (5, 2), (7, 1)]` *(Note: `(7, 1)` is currently walled off in `level_03.json`)*
* **Tiger (`T3_JUNGLE`):** Spawn `(3, 7)`, loop `(3, 7) → (3, 3) → (4, 3) → (4, 7)`, prowl `0.8` s/tile, chase `0.7` s/tile (capped `161.5` px/s), alert `3` tiles.
* **Gates & Runtime Puzzles:**
  * `G1 (3, 2)` → reveals `(4, 1), (5, 1)` · Runtime: `shortWordBuilding` (`medium`, `nature`, target `mountain` / `ភ្នំ`)
  * `G2 (5, 4)` → reveals `(6, 4), (6, 5)` · Runtime: `shortWordBuilding` (`medium`, `nature`, target `flower`)
  * `G3 (6, 6)` → reveals `(7, 5), (7, 6)` · Runtime: `syllableOrdering` (`medium`, `nature`, target `rain`)

---

### Level 4 — Ancient Temple (`ប្រាសាទបុរាណ`)
* **Asset:** [`assets/data/mazes/level_04.json`](../assets/data/mazes/level_04.json) · **Unlocked after:** Level 3 victory
* **Design Goal:** Escalate spatial pressure with **two independent Tigers** guarding an upper courtyard and lower sanctum, paired with all three medium puzzle modes across non-nature categories.

```text
# # # # # # # # #
# K . G1 . . . D #
# # # # # . # # #
# . T . . . . . #
# # . . . . . # #
# # # # # # . G2 #
# . . . . . . . #
# G3 . . . . . E #
# # # # # # # # #
```

* **Key Coordinates:** `K (1, 1)`, `E (7, 7)`, `D (1, 7)`
* **Safe Cells:** Tutorial `[(1, 1), (1, 2)]`; Alcoves `[(3, 1), (3, 7), (6, 6), (6, 1)]` (all 4 reachable)
* **Tigers:**
  * `T4_COURTYARD`: Spawn `(3, 2)`, loop `(3, 2) → (3, 6) → (4, 6) → (4, 2)`, prowl `0.8` s/tile, chase `0.7` s/tile (capped `161.5` px/s), alert `3` tiles.
  * `T4_SANCTUM`: Spawn `(6, 5)`, loop `(6, 5) → (6, 2) → (7, 2) → (7, 5)`, prowl `0.8` s/tile, chase `0.7` s/tile (capped `161.5` px/s), alert `3` tiles.
* **Gates & Runtime Puzzles:**
  * `G1 (1, 3)` → reveals `(1, 4)–(1, 7), (2, 5)` · Runtime: `pictureMatching` (`medium`, `daily_life`, target `bicycle` / `កង់`)
  * `G2 (5, 7)` → reveals `(6, 7)` · Runtime: `wordMatching` (`medium`, `food`, 4 pairs)
  * `G3 (7, 1)` → reveals `(7, 6), (7, 7)` · Runtime: `syllableOrdering` (`medium`, `education`, target `book` / `សៀវភៅ`)

---

### Level 5 — Elephant Sanctuary (`ជម្រកដំរី`)
* **Asset:** [`assets/data/mazes/level_05.json`](../assets/data/mazes/level_05.json) · **Unlocked after:** Level 4 victory
* **Design Goal:** Finale stage reversing the entry direction (`K` top-right), weaving through two dual-Tiger sanctuary galleries, and shifting Khmer challenges to **hard** tier (`5` choices/pairs, `2` max attempts, `1` max hint, no direct clues, 3-syllable words).

```text
# # # # # # # # #
# D . . . G1 . K #
# # . # # # # # #
# . . . . . T . #
# # . . . . . # #
# G2 . # # # # # #
# . . . . . . . #
# . . . . . G3 E #
# # # # # # # # #
```

* **Key Coordinates:** `K (1, 7)`, `E (7, 7)`, `D (1, 1)`
* **Safe Cells:** Tutorial `[(1, 7), (1, 6)]`; Alcoves `[(3, 1), (3, 7), (7, 1), (6, 7)]` (all 4 reachable)
* **Tigers:**
  * `T5_HALL`: Spawn `(3, 6)`, loop `(3, 6) → (3, 2) → (4, 2) → (4, 6)`, prowl `0.8` s/tile, chase `0.65` s/tile (capped `161.5` px/s), alert `3` tiles.
  * `T5_SANCTUM`: Spawn `(6, 5)`, loop `(6, 5) → (6, 2) → (7, 2) → (7, 5)`, prowl `0.8` s/tile, chase `0.65` s/tile (capped `161.5` px/s), alert `3` tiles.
* **Gates & Runtime Puzzles:**
  * `G1 (1, 5)` → reveals `(1, 4)–(1, 1), (2, 2)` · Runtime: `syllableOrdering` (`hard`, `education`, target `school` / `សាលារៀន`)
  * `G2 (5, 1)` → reveals `(6, 1)` · Runtime: `wordMatching` (`hard`, `daily_life`, 5 pairs)
  * `G3 (7, 6)` → reveals `(7, 7)` · Runtime: `pictureMatching` (`hard`, `animals`, target `butterfly` / `មេអំបៅ`)

---

## 4. Educational Difficulty Calibration

Defined in [`PuzzleDifficultyService`](../lib/features/khmer_puzzle/services/puzzle_difficulty_service.dart):

| Tier | Options / Pairs | Max Attempts | Max Hints | Direct Clues | Eligible Vocab Tiers | Used In |
| :--- | :---: | :---: | :---: | :---: | :--- | :--- |
| **Easy** | 3 / 3 | 4 | 3 | Yes | `easy` | Level 1 |
| **Medium** | 4 / 4 | 3 | 2 | Yes | `easy`, `medium` | Levels 2, 3, 4 |
| **Hard** | 5 / 5 | 2 | 1 | No | `medium`, `hard` | Level 5 |

All 15 checkpoints across Levels 1–5 serve **24 distinct, non-repeating vocabulary items** verified against [`khmer_vocabulary.json`](../assets/data/khmer_vocabulary.json).

---

## 5. Related Verification & Progress Artifacts

* **Validation Report (Levels 1–5):** [`levels_1_to_5_validation_report.artifact.md`](levels_1_to_5_validation_report.artifact.md)
* **Difficulty Progression Review:** [`levels_1_to_4_difficulty_progression.artifact.md`](levels_1_to_4_difficulty_progression.artifact.md)
* **Frozen Gameplay Contracts:** [`gameplay-freeze.md`](gameplay-freeze.md)
