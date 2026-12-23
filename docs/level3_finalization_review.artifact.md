# Level 3 "Jungle Trail" Finalization Review

## 1. Executive Summary
Level 3 ("Jungle Trail" / "ផ្លូវព្រៃ") has been fully configured, validated, and finalized. This level transitions the player into a dense jungle canopy environment (`LevelTheme.jungle`). It advances gameplay complexity by increasing Tiger speed, expanding the threat detection radius to 3 tiles, introducing multi-tier canopy pathing with 3 safe waiting alcoves, and requiring the player to solve medium-tier Khmer vocabulary puzzle gates (including syllable ordering) to reach the Elephant sanctuary.

---

## 2. Maze Architectural Layout & Grid Design
The 9×9 grid models a dense jungle path with closed outer perimeter walls and three sequential gate choke points.

### Grid Matrix (`assets/data/mazes/level_03.json`)
```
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

### Key Grid Coordinates
* **Kid Spawn (K):** `(Row 1, Col 1)` - Top-left starting corridor.
* **Elephant Goal (E):** `(Row 7, Col 7)` - Bottom-right sanctuary destination.
* **Tiger Spawn (T):** `(Row 3, Col 7)` - Upper jungle patrol start.
* **Minor Branch Reward (D):** `(Row 1, Col 7)` - Dead-end bonus scroll location.
* **Tutorial Safe Zone:** `(1,1)` and `(1,2)` - Starting corridor inaccessible to the Tiger.
* **Safe Waiting Alcoves:**
  * `(2, 5)` - Top canopy alcove (safe rest area before stepping onto Row 3 into the Tiger's upper loop).
  * `(5, 2)` - Mid-jungle alcove (safe resting spot after passing Gate 1).
  * `(7, 1)` - Lower canopy alcove (safe spot in the bottom jungle corridor).

---

## 3. Canopy Gates & Khmer Vocabulary Objectives

Progression requires solving three medium-difficulty Khmer vocabulary checkpoints:

| Gate | Grid Location | Khmer Word | Transliteration | Meaning | Category | Unlocked Path |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **G1** | `(3, 2)` | ភ្នំ | Phnom | Mountain | Nature | `(4, 1)` and `(5, 1)` |
| **G2** | `(5, 4)` | ព្រៃ | Prei | Jungle / Forest | Nature | `(6, 4)` and `(6, 5)` |
| **G3** | `(6, 6)` | ផ្កា | Pkaa | Flower | Nature | `(7, 5)` and `(7, 6)` |

### Pedagogical Scaling & Safety
* **Medium Tier Focus:** Transitions from simple 2-tile word pairing to medium-tier short word building and multi-syllable ordering (`syllableOrdering` on Gate 3).
* **Stress-Free Learning:** `puzzleTimeSpeedMultiplier` is set to `0.0`, ensuring the Tiger completely freezes whenever a Khmer puzzle gate overlay is open.

---

## 4. Tiger Patrol Dynamics & Threat Tuning

* **Obstacle ID:** `T3_JUNGLE`
* **Spawn Position:** `(3, 7)`
* **Patrol Loop (Waypoints):** `(3, 7) → (3, 3) → (4, 3) → (4, 7)` (Continuous rectangular loop traversing the central jungle corridors).
* **Speed & Threat Profile:**
  * **Prowl Pace:** `0.8` seconds per tile (33% speed increase from Level 1's `1.2` s/tile and 12.5% increase from Level 2's `0.9` s/tile).
  * **Chase Pace:** `0.7` seconds per tile (Maintained slower than Kid walk speed `0.75` s/tile so escaping is always physically possible).
  * **Proximity Alert Radius:** `3` tiles (+50% wider threat detection radius representing dense jungle audio-visual awareness).

---

## 5. Verification & Test Suite Status

All unit, maze validation, mechanics, integration, and widget tests pass clean:

* **Maze Geometry & Reachability:** Passed via `LevelConfig.validateMaze()`.
* **Loader & Config Wireup:** `thirdLevelId` registered in `level_config.dart` and `maze_level_loader.dart`.
* **Checkpoints:** Verified in `PuzzleDifficultyService`.
* **Static Analysis:** `flutter analyze` — **No issues found!**
* **Full Test Suite Execution:** `flutter test` — **380 / 380 tests passed (100% success rate)**.

---

## 6. Finalization Conclusion
Level 3 "Jungle Trail" is officially finalized, verified, data-driven, and ready for end-to-end gameplay progression!
