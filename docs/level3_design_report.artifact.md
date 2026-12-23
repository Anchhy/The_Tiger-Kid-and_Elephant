# Level 3 "Jungle Trail" Design & Architecture Report

## 1. Overview & Level Theme
Level 3 ("Jungle Trail" / "ផ្លូវព្រៃ") shifts the game environment into a dense, foliage-rich canopy setting (`LevelTheme.jungle`). It builds upon the foundational mechanics of Level 1 ("Village Trail") and Level 2 ("River Crossing") by escalating the Tiger threat parameters, introducing an expanded 3-tile proximity alert radius, and designing a multi-tier jungle canopy path with three medium-tier Khmer vocabulary checkpoints.

---

## 2. 9×9 ASCII Matrix & Grid Design
The maze layout consists of a 9×9 square grid with a closed outer wall boundary and three sequential puzzle gate choke points.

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

### Grid Marker Map
* **Kid Spawn (K):** `(Row 1, Col 1)` - Top-left starting corridor.
* **Elephant Goal (E):** `(Row 7, Col 7)` - Bottom-right sanctuary destination.
* **Tiger Spawn (T):** `(Row 3, Col 7)` - Upper jungle corridor patrol start.
* **Minor Branch Reward (D):** `(Row 1, Col 7)` - Dead-end bonus scroll.
* **Tutorial Safe Zone:** `(1, 1)` and `(1, 2)`.
* **Safe Waiting Alcoves:**
  * `(2, 5)` - Top canopy alcove (safe rest area before stepping onto Row 3 into the Tiger's upper loop).
  * `(5, 2)` - Mid-jungle alcove (safe resting spot after passing Gate 1).
  * `(7, 1)` - Lower canopy alcove (safe spot in the bottom jungle corridor).

---

## 3. Khmer Vocabulary Gates & Objectives

Level 3 utilizes `PuzzleDifficulty.medium` vocabulary focused on the `'nature'` theme:

| Gate | Location | Target Word | Transliteration | English Meaning | Category | Unlocked Path |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **G1** | `(3, 2)` | ភ្នំ | Phnom | Mountain | Nature | `(4, 1)` and `(5, 1)` |
| **G2** | `(5, 4)` | ព្រៃ | Prei | Jungle / Forest | Nature | `(6, 4)` and `(6, 5)` |
| **G3** | `(6, 6)` | ផ្កា | Pkaa | Flower | Nature | `(7, 5)` and `(7, 6)` |

* **Puzzle Mode Calibration:**
  * G1 & G2: Short Word Building (Medium difficulty, 4 choices).
  * G3: Syllable Ordering (Medium difficulty).
* **Educational Integration:** `puzzleTimeSpeedMultiplier` is set to `0.0`, ensuring the Tiger completely freezes when the player opens a Khmer puzzle overlay.

---

## 4. Tiger Threat Tuning ($T3\_JUNGLE$)

* **Tiger ID:** `T3_JUNGLE`
* **Spawn Coordinate:** `(3, 7)`
* **Patrol Loop Waypoints:** `(3, 7) → (3, 3) → (4, 3) → (4, 7)` (Continuous rectangular loop traversing the central jungle corridors).
* **Speed Profile:**
  * **Prowl Speed:** `0.8` seconds per tile (Increased speed compared to Level 2's `0.9` s/tile and Level 1's `1.2` s/tile).
  * **Chase Speed:** `0.7` seconds per tile (Calibrated below Kid walk speed `0.75` s/tile).
* **Proximity Alert Radius:** `3` tiles (Expanded detection distance representing the dense jungle audio-visual threat).

---

## 5. Progression & Test Verification
* **Data Asset:** Registered at [`assets/data/mazes/level_03.json`](file:///D:/Udemy%20Course/PROJECTS/Ongoing%20-%20The%20Tiger%20Kid%20Elephant/The_Tiger-Kid-and_Elephant/assets/data/mazes/level_03.json).
* **Loader & Config Wireup:** `thirdLevelId` added in [`level_config.dart`](file:///D:/Udemy%20Course/PROJECTS/Ongoing%20-%20The%20Tiger%20Kid%20Elephant/The_Tiger-Kid-and_Elephant/lib/features/gameplay/config/level_config.dart) and [`maze_level_loader.dart`](file:///D:/Udemy%20Course/PROJECTS/Ongoing%20-%20The%20Tiger%20Kid%20Elephant/The_Tiger-Kid-and_Elephant/lib/features/gameplay/config/maze_level_loader.dart).
* **Checkpoints:** Curated in [`PuzzleDifficultyService`](file:///D:/Udemy%20Course/PROJECTS/Ongoing%20-%20The%20Tiger%20Kid%20Elephant/The_Tiger-Kid-and_Elephant/lib/features/khmer_puzzle/services/puzzle_difficulty_service.dart#L508-L531).
* **Test Suite Verification:**
  * `flutter test` — **380 / 380 tests passed**
  * `flutter analyze` — **No issues found!**
