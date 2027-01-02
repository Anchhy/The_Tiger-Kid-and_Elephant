# Tiger, Kid, and Elephant UI style guide

Use the Angkor storybook artwork on Home and the level cards. Keep text on
high-contrast surfaces and show a symbol or label alongside colour feedback.

| Element | Style |
| --- | --- |
| Game background | Jungle green `#173A28` and deep jungle `#10281D` |
| Main action | Sandstone gold `#F1CE7F` with dark jungle text |
| Dialog and puzzle surfaces | Parchment `#FBF4E4`, sandstone borders and ink `#4A3525` |
| Puzzle feedback | Moss `#4D7741` for matched answers and terracotta `#B94A2F` for errors |
| Typography | Material text with bundled Noto Sans Khmer regular and bold. Allow 1.5 line height for stacked marks in puzzle text. |
| Controls | Give interactive targets at least 48 × 48 logical pixels. Pair icons with a label or a Khmer accessibility name. |

## Layout and interaction

- Support portrait and both landscape orientations. Respect system insets. Keep
  Home, credits, the level picker, pause menu and results scrollable.
- Fit one to five cards across the available width. Allow labels to wrap as
  text grows. Keep the download action below the update message.
- Fit the whole board with square tiles. Keep the direction pad below or beside
  the board. Holding a direction moves continuously. Releasing or cancelling
  stops touch movement. A screen-reader tap moves up to one tile.
- Levels 1–3 use bilingual themed headers, a cross pad, Wait and Swap side.
  Levels 4–5 use the compact HUD and four directions. Keep the pause control
  reachable and stop movement while paused or solving a puzzle.
- Show actual gates, score and lives. Unlock the next level after a saved win.
  Keep the current attempt blocked while an outcome is visible.

The Home information button opens [asset credits](../knowledge/khmer/ATTRIBUTION.md).
The [Week 8 report](week8-qa.md) records device coverage and test limitations.
