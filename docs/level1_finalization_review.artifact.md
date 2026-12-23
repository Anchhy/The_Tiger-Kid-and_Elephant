# Level 1 "Village Trail" Finalization

## 1. Maze Layout & Challenge Placement

The physical layout of the 9x9 grid has been finalized to provide a safe but engaging introduction to the game mechanics.

### The Route
* **Spawn (R1, C1):** The Kid spawns in the top-left corner.
* **Tutorial Corridor (R1, C1 - R1, C2):** A safe horizontal corridor where the Tiger cannot enter. This allows the player to safely learn the basic movement controls without immediate threat.
* **The Tiger Patrol (R3-R5, C1-C4):** The Tiger patrols a small, clockwise 2x3 rectangular loop in the center-left of the map.
* **The Goal (R7, C4):** The Elephant sanctuary is located in the bottom center, requiring the player to navigate a C-shaped route around the Tiger's patrol zone.

## 2. Puzzle Gates (Khmer Vocabulary)

Three puzzle gates block progression through the maze. They are spaced deliberately to pace the onboarding experience.

### Gate 1 (G1)
* **Location:** (R1, C3)
* **Target Word:** តា (Grandfather)
* **Challenge:** Very simple. Only 2 target tiles (ត, ា) and 2 distractors (ិ, ុ).
* **Reward:** Unlocks the path down the right side of the map (C4-C7). This is a completely safe area.
* **Educational Focus:** Basic consonant/vowel pairing.

### Gate 2 (G2)
* **Location:** (R5, C6)
* **Target Word:** ដៃ (Hand)
* **Challenge:** Requires the player to navigate past the Tiger's patrol loop. The player must use the Safe Alcove at (R5, C5) to wait for the Tiger to pass before stepping onto the gate.
* **Reward:** Unlocks the path leading to the bottom row (R7), pointing towards the goal.
* **Educational Focus:** Introducing left-side dependent vowels (ៃ).

### Gate 3 (G3)
* **Location:** (R7, C6)
* **Target Word:** គោ (Cow)
* **Challenge:** The final lock. It is placed just before the Elephant sanctuary.
* **Reward:** Unlocks the final two tiles leading directly to the Elephant (R7, C5 and R7, C4).
* **Educational Focus:** Split/surrounding dependent vowels (ោ).

## 3. Tiger Configuration (The Threat)

* **Speed:** 1.2 seconds per tile. This is slow enough that a young player can easily outrun or avoid it, but fast enough to require timing when crossing its path.
* **Alert Radius:** 2 tiles. If the Kid gets within 2 tiles, the Tiger is alerted.
* **Puzzle Pause:** The `puzzleTimeSpeedMultiplier` is set to `0.0`. This is the most crucial setting for Level 1. It guarantees that when the child is interacting with the Khmer vocabulary UI, the Tiger completely freezes, removing all stress from the educational component.

## 4. Onboarding Integration

The level features a 4-step guided tutorial mapped to specific grid coordinates:
1. **(1,1) Movement:** "Swipe or use arrows to move the Kid."
2. **(1,3) Puzzle:** "Match the Khmer letters to unlock the path." (Highlights the first correct tile).
3. **(3,5) The Tiger:** "Watch out for the Tiger! Hide in the safe alcove."
4. **(7,4) Victory:** "Reach the Elephant to complete the level!"