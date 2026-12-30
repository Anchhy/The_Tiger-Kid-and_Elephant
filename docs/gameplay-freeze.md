# Gameplay Freeze (M2)

From 2026-12-23 the core gameplay is frozen. No new mechanics and no balance changes. Only P0 or blocker fixes go in: a crash, a level that cannot be won or lost, a lost save, or a broken build. A P0 fix needs a regression test.

`test/features/gameplay/gameplay_contract_test.dart` enforces the contracts below. A failing contract test means a contract change. Agree it with the team first; do not update the test to make it pass.

## Frozen contracts

| Contract | Value |
| --- | --- |
| Level IDs, in order | `level_01` … `level_05` |
| Outcomes | `tigerCaughtKid`, `elephantReached`. The first one wins; later ones are ignored until `retry()`. |
| Session states | `playing`, `won`, `lost` (one life per attempt) |
| Kid speeds | Walk 170 px/s, sprint 320 px/s, 128 px tiles |
| Tiger defaults | Prowl 80 px/s, chase 150 px/s, detection 220 px, lose 300 px, lose delay 1 s, line of sight on |
| Fairness | The chase is capped at 95% of the Kid's walk (`TigerDifficulty.fairChaseRatio`) |
| Maze file keys | The level, Tiger and gate keys listed in the contract test. `chaseSecondsPerTile` is optional. |
| `puzzleTimeSpeedMultiplier` | Must stay `0`. The engine pauses while a puzzle is open, and Tiger creep is not implemented. |

## Win and lose rules (verified)

`test/features/gameplay/level_rules_test.dart` checks these rules for all five shipped levels (every entry in `mazeLevelAssets`) and for a test-only maze with five gates and two Tigers.

- **Win:** the Elephant only counts after every gate is solved, in order. A win freezes the Kid and every Tiger, and a later touch changes nothing.
- **Lose:** any Tiger's box touching the Kid's box during a frame is a catch, except while the Kid is on a safe tile. On Levels 4 and 5 this is checked for each of the two Tigers.
- **Retry:** the Kid and Tigers return to spawn, Tigers go back to prowling, gates relock, and the score and cleared gates reset to 0. The retried attempt can be won.
- **Gates:** a wrong answer keeps the gate shut and scores nothing. No catch happens while a puzzle is opening. A puzzle finished after a retry is ignored.

## Levels 4 and 5 (shipped)

Both were added as data only, with no engine changes, as planned: `level_04.json` and `level_05.json` are in `mazeLevelAssets`, and each gate has a curated question in `PuzzleDifficultyService`. The campaign now runs from Level 1 to Level 5. Winning Level 5 unlocks nothing further.

To add or replace a maze, M1 edits `assets/data/mazes/level_0N.json` in the frozen format with `levelNumber` N. A level with no curated question for a gate falls back to the puzzle module's profile for that level.

## Changes after the freeze date

- **Swipe-to-step drag input** (Angkor UI upgrade, 2026-12-25). It only applies to skinned levels and changes input, not the rules above. Every contract and rules test still passes with it.

## Known open items (not blockers)

- In `level_03.json`, safe alcove (7,1) cannot be reached. It is harmless (the Tiger cannot enter it either), and M1 can remove it or open a path to it.
