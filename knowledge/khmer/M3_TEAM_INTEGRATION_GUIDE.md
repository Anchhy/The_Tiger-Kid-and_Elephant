# M3 Team Integration Guide (Week 2 Updated)

> **Module Ownership**: M3 owns `lib/features/khmer_puzzle/`, `assets/data/khmer_vocabulary.json`, `assets/images/` + `assets/{ui,icons,environments,audio}/`, `knowledge/khmer/`, and `test/features/khmer_puzzle/`. M5's landscape starter shell (`lib/main.dart`, `lib/screens/home_screen.dart`, `lib/screens/game_screen.dart`) is now live on `main`; M1/M2/M4 modules continue developing in their own scopes.

---

## 1. Public Import

All external modules import only the M3 barrel file:

```dart
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
```

---

## 2. For M1 — Level Developer

M3 receives level puzzle requirements via `PuzzleRequest` (or raw JSON parsed by `PuzzleRequest.fromJson`).

### Level Checkpoint JSON Example

```json
{
  "levelId": "level_01_gate_a",
  "puzzleType": "syllable_ordering",
  "difficulty": "easy",
  "category": "animals",
  "configuration": {
    "targetVocabularyId": "elephant",
    "requireVerifiedSyllables": true,
    "requireImage": false
  }
}
```

- **Accepted `puzzleType` strings**: `"picture_matching"` (`"pictureMatching"`), `"word_matching"` (`"wordMatching"`), `"syllable_ordering"` (`"syllableOrdering"`), `"short_word_building"` (`"shortWordBuilding"`).
- **Short Khmer Word Focus**: M3 prioritizes 1-syllable words on `easy` (`preferSingleSyllable: true`, `maxSyllables: 2`) and 1–2 syllable words across `medium`/`hard`. Level 1 gate words (`តា`, `ដៃ`, `គោ`) and curated Consonant+Vowel tiles can be launched via `PuzzleType.shortWordBuilding` or `ShortWordBuildingGenerator.fromGateTiles(...)`.
- **Accepted `difficulty` strings**: `"easy"`, `"medium"`, `"hard"`.
- **Optional `category`**: `"animals"`, `"family"`, `"food"`, `"nature"`, `"education"`, `"daily_life"`, etc.

---

## 3. For M4 — UI/UX & Animation Developer

M3 provides three self-contained puzzle widgets (`PictureMatchingWidget`, `WordMatchingWidget`, `SyllableOrderingWidget`) consuming `PuzzlePresentation` (`PuzzlePrompt`)—never exposing internal answer keys.

### Embedding M3 Widgets Inside M4 Screens

```dart
PictureMatchingWidget(
  puzzle: puzzle,
  isLoading: isLoading,
  errorMessage: errorMessage,
  onRetry: reloadPuzzle,
  onClose: closeOverlay,
  onOptionSelected: (PuzzleOption option) {
    // Optional sound/highlight hook
  },
  onHintRequested: (HintResponse hint) {
    // Optional hint animation/sound hook
  },
  onCompleted: (PuzzleResult result) {
    // Forward completion to M2/M5
  },
  imageBuilder: (context, imagePath) {
    // Optional M4 stone-tablet or parchment image frame
    return Image.asset(imagePath, fit: BoxFit.contain);
  },
)
```

- See [M3_UI_SPECIFICATION.md](file:///e:/Khmer-guessing-word/knowledge/khmer/M3_UI_SPECIFICATION.md) for visual states, `KhmerTextUtils.khmerTextStyle` (`height: 1.5`), and responsive breakpoints (`320px`–`1024px`).

---

## 4. For M5 — Integration & Mobile Developer (and M2 Gameplay)

### Option A: Flame `GameScreen` Modal Overlay (`KhmerPuzzleScreen.showAsDialog`)

Drop directly into `lib/screens/game_screen.dart` when Kid reaches an M2 temple/village checkpoint:

```dart
game.pauseEngine();
final event = await KhmerPuzzleScreen.showAsDialog(
  context,
  request: PuzzleRequest.fromJson(checkpointJson),
  onAnswerFeedback: (result) {
    // Live feedback sound or Tiger proximity hint cue
  },
  onCompletionEvent: (event) {
    // Immediate completion callback if desired before modal closes
  },
);
game.resumeEngine();

if (event != null && event.isCorrect) {
  // M2: unlock maze path & advance Kid
  // M5: save event.toJson() score & completion state
}
```

You can also run `PuzzleIntegrationExampleScreen` to test M1 checkpoint JSON triggers, live `onAnswerFeedback`/`onHintRequested` logs, and `PuzzleCompletionEvent` emission end-to-end.

### Word Matching Overlay Drop-In (`T57` → `T64`)

For `lib/screens/game_screen.dart`, Word Matching checkpoints or overlays can be launched directly with `WordMatchingScreen.showAsOverlay` (or embedded/pushed via `WordMatchingScreen.fromRequest`), with live per-pair progress forwarded through `onPairMatched`:

```dart
game.pauseEngine();
final event = await WordMatchingScreen.showAsOverlay(
  context,
  request: PuzzleRequest(
    levelId: widget.levelId,
    puzzleType: PuzzleType.wordMatching,
    difficulty: PuzzleDifficulty.easy,
    category: 'food',
  ),
  onPairMatched: (result) {
    // Live per-pair match feedback while overlay stays open
  },
  onAnswerFeedback: (result) {
    // Live match / mismatch cue
  },
  onHintRequested: (hint) {
    // Live hint telemetry or sound cue
  },
);
game.resumeEngine();
```

### Option B: Screen-Level Navigation (`KhmerPuzzleScreen.fromRequest`)

```dart
KhmerPuzzleScreen.fromRequest(
  request: PuzzleRequest(
    levelId: 'level_01_gate_a',
    puzzleType: PuzzleType.syllableOrdering,
    difficulty: PuzzleDifficulty.easy,
    category: 'animals',
  ),
  repository: sharedRepository,
  onCompletionEvent: (PuzzleCompletionEvent event) {
    if (event.isCorrect) {
      // M2: unlock maze route / resume kid movement
      // M5: save completion & unlock next level
    }
  },
)
```

### Option C: Headless Adapter API (`PuzzleIntegrationAdapter`)

```dart
final adapter = PuzzleIntegrationAdapter(
  repository: KhmerPuzzleRepository(),
  scoreCalculator: (result) =>
      (100 - (result.attempts - 1) * 20 - result.hintsUsed * 10).clamp(10, 100),
);

final loadOutcome = await adapter.loadPuzzleFromJson(levelConfigJson);
if (!loadOutcome.isSuccess) {
  // Structured error: loadOutcome.error!.code & loadOutcome.error!.message
  return;
}

final puzzle = loadOutcome.puzzle!;
final hintSession = adapter.startHintSession(puzzle);
final hint = adapter.requestHint(hintSession);

final submission = adapter.submitAnswer(
  request: PuzzleRequest.fromJson(levelConfigJson),
  puzzle: puzzle,
  selectedSyllables: userOrder,
  attempts: 1,
  hintsUsed: hintSession.hintsUsed,
);

final PuzzleCompletionEvent? event = submission.completionEvent;
if (event != null) {
  // Persist event.toJson() in M5 storage and notify M2 maze door
}
```

### Option C: Multi-Question Session Engine (`GameSessionManager`)

Use `GameSessionManager` (`GameConfig`, `GameResult`, `GameScoreManager`, `LivesManager`) for standalone multi-round practice or 10-question mini-game sessions:

```dart
final session = GameSessionManager(repository: KhmerPuzzleRepository());
await session.startSession(
  const GameConfig(
    questionsPerSession: 10,
    initialLives: 3,
    difficulty: PuzzleDifficulty.easy,
    puzzleType: PuzzleType.pictureMatching,
  ),
);

session.beginPlaying();
final hint = session.requestHint(); // 0 life loss; -2 hint penalty applied once/question
final answerResult = session.submitAnswer(selectedOptionId: chosenOptionId);
final hasMore = await session.nextQuestion();

if (session.status == GameSessionStatus.completed ||
    session.status == GameSessionStatus.gameOver) {
  final GameResult summary = session.buildResult();
  // Persist summary.toJson() (totalScore, accuracyPercentage, starRating, maxStreak) in M5
}
```

### Level Difficulty Configuration (`T58`) & Completion Event Persistence (`T59`)

Levels 1–5 (`level_01`–`level_05`) map automatically to calibrated `easy`, `medium`, and `hard` settings via `PuzzleDifficultyService` and `PuzzleIntegrationAdapter`:

```dart
const difficultyService = PuzzleDifficultyService();
final request = difficultyService.buildRequestForLevel(levelId: widget.levelId);
// Levels 1–2 -> easy (3 options/pairs, 4 attempts, 3 hints)
// Levels 3–4 -> medium (4 options/pairs, 3 attempts, 2 hints)
// Level 5    -> hard (5 options/pairs, 2 attempts, 1 hint)

final loadOutcome = await adapter.loadPuzzleForLevel(levelId: widget.levelId);

// Round-trip completion events for M5 storage:
final jsonMap = event.toJson();
final restored = PuzzleCompletionEvent.fromJson(jsonMap);
if (restored.isPassed) {
  // Unlock next maze checkpoint or level
} else if (restored.isFailed) {
  // Trigger Tiger chase penalty or retry flow
}
```

### Structured Error Codes

- `INVALID_REQUEST` — Missing/invalid `levelId`, `difficulty`, or config types.
- `UNSUPPORTED_PUZZLE_TYPE` — Unknown `puzzleType` string.
- `VOCABULARY_LOAD_ERROR` — Malformed or empty JSON dataset.
- `INSUFFICIENT_VOCABULARY` — Not enough eligible/verified items for the requested category/difficulty/image constraints.
- `UNKNOWN_PUZZLE_ID` — Submitted against a puzzle with an empty ID.

---

## 5. Unresolved Questions Requiring Teammate Agreement

1. **M1 & M5 — Level Config Schema**: Confirm exact JSON key names (`levelId`, `puzzleType`, `difficulty`, `category`, `configuration`) in M1's maze level files.
2. **M2 & M5 — Scoring & Failure Rules**: Confirm whether M3 should compute `PuzzleCompletionEvent.score` / `GameResult.totalScore` using M3 defaults or defer scoring to M5, and confirm what happens in M2's tiger chase if `isCompleted && !isCorrect`.
3. **M4 — Khmer Font & Stone-Tile Theme**: Confirm the licensed Khmer font family to bundle in `pubspec.yaml` and whether M4 wants a `tileBuilder` hook on `SyllableOrderingWidget`.
4. **Linguistic Sign-Off**: Confirm native Khmer teacher review of `knowledge/khmer/examples/initial_vocabulary.json` and `verification.example` in `assets/data/khmer_vocabulary.json`.

---

## 6. Team Repository Upload & Merge Checklist

`lib/main.dart` remains untouched in this workspace so M3 merges cleanly alongside M1, M2, M4, and M5 without entry-point conflicts.

### M3-Owned Files to Copy / Commit

- `lib/features/khmer_puzzle/` — Full M3 module source (models, data loader, repository, generators, services, integration adapters, widgets, screens, and barrel `khmer_puzzle.dart`)
- `assets/data/khmer_vocabulary.json` — Playable 15-word dataset
- `assets/images/` — M3 vocabulary illustrations, characters, UI buttons/icons, backgrounds, levels, and rewards
- `knowledge/khmer/` — Linguistic references, vocabulary schema, QA reports, teacher checklist, and team docs
- `test/features/khmer_puzzle/` — Automated M3 test suite (`15` test files)
- `pubspec.yaml` — Merge only the `flutter.assets` entries when integrating into the shared team repository (do not overwrite teammates' dependencies or app metadata)

### Pre-Push Verification Commands

```bash
dart format .
flutter analyze
flutter test
```
