# Gameplay Requirements & Difficulty Review

## 1. Core Gameplay Mechanics

### The Kid (Player)
* **Objective:** Navigate the 9x9 grid to reach the Elephant sanctuary while avoiding the Tiger and solving Khmer vocabulary puzzles.
* **Safe Zones:** The player can utilize `tutorialSafeZone` (completely inaccessible to the Tiger) and `safeWaitingAlcoves` (recessed tiles just outside the Tiger's patrol loop) to rest and plan their path.

### The Tiger (Obstacle)
* **Patrol Mode:** Follows `patrolWaypoints` continuously. Speed is defined by `secondsPerTile`.
* **Chase Mode:** Triggered when the Kid enters the `proximityAlertRadius` (currently set to 2 tiles) and line-of-sight is established.
* **Puzzle Forgiveness:** Controlled by `puzzleTimeSpeedMultiplier`. Currently set to `0.0`, meaning the Tiger completely pauses while the young learner is focused on solving a Khmer puzzle gate.

### Puzzle Gates (Educational Core)
* **Mechanic:** Player must match `targetTiles` (Khmer characters/vowels) amidst `distractorTiles` to form a valid word.
* **Reward:** Solving a gate reveals `tilesToReveal`, opening up the physical path forward in the maze.

### The Elephant (Goal & Scoring)
* **Scoring (FR-LV-02):** Reaching the Elephant calculates a 1-to-3 star rating.
  * 🌟🌟🌟: 0 wrong attempts, 0 hints used.
  * 🌟🌟: ≤ 2 wrong attempts, ≤ 1 hint used.
  * 🌟: Level completed (all other scenarios).

---

## 2. Difficulty Progression (Level 1 vs Level 2)

The transition from Level 1 to Level 2 demonstrates a healthy, incremental difficulty curve suited for educational games.

| Metric | Level 1: Village Trail | Level 2: River Crossing | Analysis |
| :--- | :--- | :--- | :--- |
| **Maze Layout** | Simple C-shape loop. | Winding path with central choke points. | Requires more spatial awareness and deliberate use of safe alcoves. |
| **Tiger Speed** | 1.2 seconds / tile | 1.0 seconds / tile | **+20% Speed Increase**. Forces quicker decision-making without being overly punishing. |
| **Tiger Patrol Size** | 4-point small loop. | 4-point wide vertical loop. | Tiger covers more ground, meaning the player must time their puzzle approaches better. |
| **Onboarding** | 4-Step Guided Tutorial | 1-Step Intro | Removes hand-holding. The player is expected to know how to move, solve, and hide. |
| **Gate Distractors** | 2 per gate | 2 per gate | Kept stable to isolate the difficulty increase to the maze/tiger mechanics rather than overwhelming the vocabulary learning. |

---

## 3. Educational Curriculum Scaling

> [!TIP]
> **Pedagogical Pacing**
> The game intelligently pairs the mechanical difficulty of the maze with thematic vocabulary lessons.

* **Level 1 (Foundations):** Focuses on highly recognizable, everyday concepts.
  * **តា (Ta):** Grandfather
  * **ដៃ (Dai):** Hand
  * **គោ (Ko):** Cow
* **Level 2 (Nature & Environment):** Progresses to environmental elements, matching the "River Crossing" theme.
  * **ទឹក (Tuek):** Water
  * **ដី (Dei):** Dirt/Earth
  * **ត្រី (Trey):** Fish

---

## 4. Recommendations for Levels 3-5

To maintain this steady progression curve for the remaining levels, consider the following parameters:

> [!IMPORTANT]
> **Future Level Scaling**
> * **Level 3:** Increase Tiger `proximityAlertRadius` to 3. Add a second Tiger on a disjointed patrol loop.
> * **Level 4:** Increase puzzle `distractorTiles` from 2 to 4. Change `puzzleTimeSpeedMultiplier` from `0.0` to `0.2` (Tiger creeps very slowly during puzzles, adding mild time pressure).
> * **Level 5:** Tiger speed hits 0.8s/tile. Vocabulary shifts to complex, multi-syllable Khmer words.