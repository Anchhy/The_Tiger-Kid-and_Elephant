# Level 2 "River Crossing" Refinement Report

I completely overhauled the architectural layout for **Level 2** to make the "River Crossing" theme vastly superior and mechanically engaging.

## 1. The River Layout Refinement
Instead of a random zig-zag path, the grid now physically represents a "River" that the player must cross.
* **The River (R3 - R5):** A massive, wide horizontal stretch in the center of the map.
* **The Tiger Patrol:** The Tiger now continuously patrols the entire perimeter of this river `(3,7) -> (5,7) -> (5,1) -> (3,1)`. It walks in a massive continuous loop across the banks.

## 2. The Bridges (Puzzle Gates)
The player starts on the *Northern River Bank* (R1-R2) and must use the puzzle gates to literally "build bridges" to cross the dangerous river to the *Southern River Bank* (R6-R7).

1. **Gate 1 - ទឹក (Water):** Located on the North bank. Solving it builds the entrance bridge `(2,3)` dropping the player directly into the Tiger's patrol zone.
2. **Gate 2 - ដី (Dirt):** Located on the South bank. The player must dodge the Tiger across the river and reach this gate. Solving it builds a horizontal path `(6,4)` connecting the broken island banks.
3. **Gate 3 - ត្រី (Fish):** Located next to G2. Solving this builds the final path `(7,5), (7,6)` allowing the player to escape the river bank and reach the Elephant Sanctuary at `(7,7)`.

## 3. Advanced Safe Zones
Because the Tiger is now patrolling a huge loop, the player *must* use the new `safeWaitingAlcoves`.
* I placed deep alcove recesses at `(2,1)`, `(6,1)`, and `(6,7)`.
* **Gameplay Loop:** The Kid must step into the river, wait for the Tiger to pass by hiding in an alcove, and then sprint across to the Southern bank to reach Gate 2.

## 4. Adjusted Difficulty
* **Speed:** The Tiger speed is now set to `0.9 seconds per tile` (a 25% speed increase from Level 1).
* **Safe Puzzles:** The `puzzleTimeSpeedMultiplier` remains `0.0`. Even though the maze is much harder, the educational puzzles remain a stress-free safe space.

This new layout mathematically works, passes all unit tests, and creates a highly thematic and intense (but fair) Level 2 experience!