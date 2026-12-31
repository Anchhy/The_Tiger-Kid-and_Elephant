# Week 7 M3 handover · The Tiger, Kid, and Elephant

SEK THORN · Khmer Puzzle Developer · 31 December 2026

Team baseline `9325326`. The M3 code and integration contracts are frozen for review. Language review remains open.

## T121 · Five-level configuration

These are the immutable M3 assignments. Columns follow the actual G1–G3 route order. The final column gives the maximum attempts and hints per round.

| Level | Tier | G1 | G2 | G3 | Attempts / hints |
| --- | --- | --- | --- | --- | --- |
| `level_01` | Easy | Picture · cow · 3 choices | Match · 3 food pairs | Build · ta | 4 / 3 |
| `level_02` | Medium | Build · monkey | Build · star | Order · forest | 3 / 2 |
| `level_03` | Medium | Build · mountain | Build · flower | Order · rain | 3 / 2 |
| `level_04` | Medium | Picture · bicycle · 4 choices | Match · 4 food pairs | Order · book | 3 / 2 |
| `level_05` | Hard | Order · school | Match · 5 daily_life pairs | Picture · butterfly · 5 choices | 2 / 1 |

Picture means Picture Matching, Match means Word Matching, Build means Short Word Building and Order means Syllable Ordering. Level 2 now resolves to medium through both the profile and gate APIs. Medium permits easy and medium vocabulary. Hard permits medium and hard vocabulary.

A pass through all 15 M3 gates serves 12 fixed words and 12 pair words, with 24 distinct targets. Level 5 G2 uses four verified hard words (`farmer`, `bridge`, `drum` and `key`) and one verified medium word (`house`). The medium word `bicycle` belongs to Level 4 G1. The matching pool excludes it even without shared history. No pending segmentation was promoted to fill a slot. A sixth level has no assignment.

**Host difference.** The shipped `PlayableMaze` uses three easy matching lessons on Level 1. The 24-target guarantee covers the M3 assignments above. The host supplies different requests on Level 1 and consumes the M3 table on Levels 2–5. The freeze preserves the host’s behavior and maze data.

## T122 · Content

The [dataset report](DATA_VALIDATION_REPORT.md) covers 65 entries, distributed as 25 easy, 20 medium and 20 hard. All 63 distinct PNG files decode. The validator found no errors and 76 pending-review warnings. The [teacher queue](VOCABULARY_ACCURACY_REVIEW.md) lists 11 segment decisions and concerns for the 65 examples. Preserve the current flags until those decisions are recorded.

## T123 · Integration and verification

The [integration contract](M3_INTEGRATION_CONTRACT.md) preserves all 49 barrel exports and seven aliases, four puzzle modes, request and completion serialization, score and hint services, and both session APIs. M3 owns question selection and feedback. M1 and M2 retain maze and gameplay ownership, M4 retains global visuals and M5 retains navigation and persistence.

The [QA report](M3_QA_REPORT.md) documents regression coverage and reproduction commands. Review the Level 1 host choice with the gameplay team before treating this table as the exact live route. No change to the host, dependencies, images or runtime vocabulary was needed.
