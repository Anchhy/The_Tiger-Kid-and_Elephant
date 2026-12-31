# M3 integration contract · Week 7 freeze

M1, M2, M4 and M5 can continue using the existing [public entry point](../../lib/features/khmer_puzzle/khmer_puzzle.dart). No exported symbols, public signatures, request keys, completion fields or enum values changed in T121–T123.

```dart
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
```

## M1 and M2 · Gate selection

Use `getAssignedQuestionsForLevel` for the immutable route list. Use `buildRequestForCheckpoint` or `loadPuzzleForCheckpoint` with one selector, either `gateId` or one-based `checkpointOrder`. The [five-level table](M3_FINAL_REPORT.md) fixes the three gates on each route. Missing, conflicting or unknown selectors return a null request or an `INVALID_REQUEST` outcome without a puzzle. `level_06` has no curated gates. The separate `getProfileForLevel` and `buildRequestForLevel` APIs retain numeric parsing, clamping and custom overrides. A profile is a general recommendation. It does not identify a gate.

The [host maze builder](../../lib/features/gameplay/config/playable_maze.dart) supplies its own easy Word Matching lessons for Level 1, in family, food and animals order. Levels 2–5 consume the M3 assignments. Gate IDs and order bind the modules. Some legacy maze `formedWord` and `targetTiles` values differ from curated targets, especially on Levels 1–3. Use the request selected by the host. Keep pause, gate unlock, retry, campaign end and save decisions with the host under the [gameplay freeze](../../docs/gameplay-freeze.md).

## Adapter and generator

```dart
final repository = KhmerPuzzleRepository();
final adapter = PuzzleIntegrationAdapter(repository: repository);
final outcome = await adapter.loadPuzzleForCheckpoint(
  levelId: 'level_05',
  gateId: 'G2',
  useKhmerDefinitions: true,
  avoidRepeats: true,
);
final PuzzlePresentation? prompt = outcome.presentation;
```

- `PuzzleRequest` carries `levelId`, `puzzleType`, `difficulty`, optional `category` and `configuration`. Use `fromJson` and `toJson` at the data boundary. `loadPuzzleFromJson` and `loadPuzzle` remain available.
- Curated requests require verified spelling, meaning and segments. Picture matching requires an image. Word Matching has no pinned target. The generator honors `requireVerifiedSyllables` for matching. Fully verified unpinned matching requests for a campaign category and difficulty use permitted tiers and exclude fixed gate words before shuffling. This also applies to equivalent standalone requests. Exhausted history cannot reintroduce those words.
- Reuse an adapter with `avoidRepeats: true` for tracked rounds. `askedVocabularyIds` includes every left-side pair ID's vocabulary word. `resetAskedHistory()` starts a new history. Tracking is in memory and defaults to off. A standalone Level 5 G2 still draws the same five words, with randomized column order.
- Check `isSuccess` and `error` before using a loaded round. Error codes include `INVALID_REQUEST`, `UNSUPPORTED_PUZZLE_TYPE`, `INSUFFICIENT_VOCABULARY`, `VOCABULARY_LOAD_ERROR` and `LOAD_ERROR`. A submission with a blank puzzle ID reports `UNKNOWN_PUZZLE_ID`.

## M4 · Presentation and input

`PuzzlePresentation` aliases `PuzzlePrompt`. Render the instruction, meaning or image clue, option labels, shuffled chips, expected tile count and attempt or hint limits. Pass opaque option IDs back unchanged. Keep the full `Puzzle`, target metadata and `PuzzleAnswerKey` in the controller or built-in widget. The barrel exposes engine types to trusted code. Do not serialize them into a prompt, reveal mappings or render educational notes before submission.

| Mode | Input to `submitAnswer` | Completion rule |
| --- | --- | --- |
| Picture Matching | `selectedOptionId` | Correct choice |
| Word Matching | `leftOptionId` and `rightOptionId` | Every distinct pair matched |
| Syllable Ordering | `selectedSyllables` | Exact stored sequence |
| Short Word Building | `selectedSyllables` | Correct formation tiles from the bank |

Use the same request, adapter and puzzle instance throughout a round. Pass one-based `attempts` and current `hintsUsed`. Use `startHintSession` and `requestHint` for progressive hints. Invalid input, partial matches and replays cannot complete a round. A final valid wrong answer yields a failed completion with zero reward.

## M2 and M5 · Screens, results and sessions

```dart
final request = const PuzzleDifficultyService().buildRequestForCheckpoint(
  levelId: 'level_05',
  gateId: 'G1',
)!;
final event = await KhmerPuzzleScreen.showAsDialog(
  context,
  request: request,
  adapter: adapter,
);
```

`KhmerPuzzleScreen.fromRequest` also supports embedding. `onAnswerFeedback`, `onPairMatched` and `onHintRequested` are intermediate signals. `onCompleted` receives the terminal scored result and `onCompletionEvent` receives the host payload. A dialog can close with null. Consume the callback or returned event once. Only `isPassed` opens a gate. Ignore stale events after retry.

`PuzzleCompletionEvent` preserves level, puzzle and vocabulary IDs, type, difficulty, completion and correctness flags, attempts, hints, feedback and educational note. `score`, `starsEarned` and `reward` remain optional for older saves. For unpinned matching, the terminal pair can determine `vocabularyId`. Use `puzzleId` to deduplicate awards. The host owns persistence.

`PuzzleSessionController` manages a single round. `GameSessionManager` manages a configured series with `GameScoreManager` and `LivesManager`. Use `currentPresentation` for rendering and `buildResult()` for the summary. Hints cost no life. Session lives are separate from maze attempts. See the [QA evidence](M3_QA_REPORT.md).
