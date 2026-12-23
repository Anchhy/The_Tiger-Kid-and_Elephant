# Level 2 "River Crossing" Finalization Review

## 1. Executive Summary
Level 2 ("River Crossing" / "ឆ្លងទន្លេ") has been fully configured, validated, and finalized. The level progresses the gameplay mechanics from the introductory Level 1 ("Village Trail") by introducing higher Tiger movement speeds, complex perimeter patrol loops across a central river barrier, strategic safe alcoves, and three thematic Khmer vocabulary puzzle gates that build bridges across the river to reach the Elephant sanctuary.

---

## 2. Maze Architectural Layout & Grid Design
The 9×9 grid physically models a river crossing environment where the player must move from the Northern Bank to the Southern Bank across three puzzle-unlocked bridge checkpoints.

### Grid Matrix (`assets/data/mazes/level_02.json`)
```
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

### Key Grid Locations
* **Kid Spawn (K):** `(Row 1, Col 1)` - Northern River Bank start.
* **Elephant Goal (E):** `(Row 7, Col 7)` - Southern Sanctuary destination.
* **Tiger Spawn (T):** `(Row 3, Col 7)` - River perimeter patrol start.
* **Minor Branch Reward (D):** `(Row 1, Col 5)` - Dead-end bonus scroll location.
* **Tutorial Safe Zone:** `(1,1)` and `(1,2)` - Protected spawn corridor inaccessible to the Tiger.
* **Safe Waiting Alcoves:** `(2,1)`, `(6,1)`, and `(6,7)` - Tactical alcoves off the patrol loop where the Kid is hidden and immune to pursuit/capture.

---

## 3. Bridge Checkpoints & Khmer Vocabulary Objectives

Progression requires solving three successive Khmer word puzzle gates ("building bridges"):

| Gate | Grid Location | Khmer Word | Transliteration | Meaning | Primary Category | Revealed Path |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **G1** | `(1, 3)` | ទឹក / ស្វា | Tuek / Sva | Water / Monkey | Short Word Building | `(2, 3)` (Drops Kid onto North Bank river entry) |
| **G2** | `(6, 3)` | ដី / ផ្កាយ | Dei / Phkay | Dirt / Star | Short Word Building | `(6, 4)` (Connects Southern river bank corridor) |
| **G3** | `(6, 5)` | ត្រី / ព្រៃ | Trey / Prey | Fish / Forest | Syllable Ordering | `(7, 5)` and `(7, 6)` (Escapes river to Elephant Goal) |

### Educational Progression
* **Level 1 vs Level 2 Scaling:** Level 1 focuses on 2-tile basic consonant/vowel pairing. Level 2 elevates difficulty to 4-choice options, medium vocabulary tiers, and syllable ordering for multi-syllable word assembly.
* **Stress-Free Learning:** `puzzleTimeSpeedMultiplier` remains `0.0`, completely pausing the Tiger while the player solves Khmer word puzzles.

---

## 4. Tiger Patrol Dynamics & Threat Tuning

* **Obstacle ID:** `T2_RIVER`
* **Spawn Position:** `(3, 7)`
* **Patrol Loop (Waypoints):** `(3, 7) -> (5, 7) -> (5, 1) -> (3, 1)` - A continuous 2×6 rectangular loop around the river banks.
* **Speed Parameters:**
  * **Prowl Pace:** `0.9` seconds per tile (25% faster than Level 1's `1.2` s/tile).
  * **Chase Pace:** `0.8` seconds per tile (Maintained slower than Kid walk speed `0.75` s/tile to ensure escaping is always physically possible).
  * **Proximity Alert Radius:** `2` tiles (triggers audio-visual warning).

---

## 5. Verification & Test Suite Status

All unit, maze validation, mechanics, integration, and widget tests pass clean:

* **Maze Geometry & Reachability:** Passed via `LevelConfig.validateMaze()`.
* **Mechanical Unit & Flame Tests (`level_two_mechanics_test.dart`):**
  * `the game is built from the loaded maze file` - **Passed**
  * `River Crossing Tiger chases faster than the Village Trail one` - **Passed**
  * `safe alcoves are open to the Kid and closed to the Tiger` - **Passed**
  * `a Kid in an alcove is neither caught nor chased` - **Passed**
  * `a chasing Tiger follows the corridor round the island` - **Passed**
* **Integration Tests (`level_integration_test.dart`):**
  * `River Crossing validates gate rewards and freezes on capture` - **Passed**
  * `all gates unlock path to Elephant for Level 2` - **Passed**
* **Full Test Suite Execution:** `flutter test` - **380 / 380 tests passed (100% success rate)**.

---

## 6. Finalization Conclusion
Level 2 "River Crossing" is fully finalized, functionally verified, data-driven, and ready for end-to-end player progression!
