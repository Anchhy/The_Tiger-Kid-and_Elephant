# Tiger, Kid, and Elephant UI style guide

Use the repository’s Angkor storybook mockups and existing art. The Home and
level selector place clear text over the existing temple backdrop. Puzzles and
level results use parchment surfaces. The maze uses a camera that fits the full
board between the HUD and the controls.

| Element | Style |
| --- | --- |
| Game background | Jungle green `#173A28` and deep jungle `#10281D` |
| Main action | Sandstone gold `#F1CE7F` with dark jungle text |
| Dialog and puzzle surfaces | Parchment `#FBF4E4`, sandstone borders and ink `#4A3525` |
| Puzzle feedback | Moss `#4D7741` for matched answers and terracotta `#B94A2F` for errors, with an icon or text |
| Typography | Platform Material text with bundled Noto Sans Khmer regular and bold as a fallback. Use the puzzle module’s Khmer line height of 1.5 for stacked marks and wrapping. |
| Spacing | Use 8–12 dp between adjacent controls, 16–24 dp for screen padding, and at least 48 × 48 dp for direction buttons and primary actions. |
| Icons | Use the stone stele for gates and Material icons for back, locked, directions, replay and home. Pair icons with a label or accessible name. |

Android opens in landscape. Menus and results scroll at short heights, and the
selector wraps. The direction pad is beside the Flame canvas on wide displays
and below it on narrow displays. The puzzle route pauses the maze and clears
held input until it closes. Victory and Game Over block gameplay actions until
the player leaves the result or starts another attempt.

Keep HUD counters tied to gameplay state. The current maze HUD shows the level
number and solved gates. The shipped controls are movement, back, and the
actions shown after an outcome. Levels 2–5 are visibly locked.
