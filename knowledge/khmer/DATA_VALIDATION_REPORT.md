# T122 · Runtime vocabulary validation

The Week 7 audit covers [the game’s bundled JSON](../../assets/data/khmer_vocabulary.json) at the five-level freeze. The 50-record [research sample](examples/initial_vocabulary.json) has its own validator test and historical [teacher checklist](TEACHER_REVIEW_CHECKLIST.md). Its IDs and counts do not describe the game.

## Results

| Check | Runtime result |
| --- | --- |
| Records and required fields | 65 valid, 0 errors, 0 missing fields |
| Unique IDs, Khmer headwords, primary English labels and Khmer definitions | 65 each |
| Stored spelling and meaning flags | 65 verified in each field |
| Segments | 65 exact joins, 54 marked verified, 11 pending |
| Multiple segments | 39 lists, 29 verified and eligible for ordering before category and difficulty filters |
| Examples | 65 contain their headword, all 65 pending |
| Warnings | 76 on 65 records, comprising 65 `WARN_UNVERIFIED_EXAMPLE` and 11 `WARN_UNVERIFIED_SYLLABLES` |
| Progressive hints | 195 populated, three distinct clues per record |
| Short Word Building | 21 curated banks, each with two distinct distractors and one solution |
| Illustrations | 65 references to 63 distinct bundled PNGs, 0 missing or undecodable |

| Category | Easy | Medium | Hard | Total |
| --- | ---: | ---: | ---: | ---: |
| animals | 8 | 4 | 2 | 14 |
| daily_life | 2 | 4 | 8 | 14 |
| education | 0 | 2 | 5 | 7 |
| family | 7 | 0 | 0 | 7 |
| food | 5 | 5 | 2 | 12 |
| nature | 3 | 5 | 3 | 11 |
| **All** | **25** | **20** | **20** | **65** |

## Reproduce the audit

Run from the Flutter project root.

```sh
flutter test --no-pub test/features/khmer_puzzle/vocabulary_dataset_test.dart test/features/khmer_puzzle/answer_accuracy_test.dart test/features/khmer_puzzle/vocabulary_validator_test.dart
```

The validator checks schema, duplicate records, verification metadata and segmentation. The dataset tests also load each distinct image through the Flutter bundle, check its PNG signature, decode a frame and check its dimensions. `dad` shares `father.png` and `ta` shares `grandfather.png`. The illustration check verifies files and decoding only.

The [accuracy review](VOCABULARY_ACCURACY_REVIEW.md) records the outstanding language decisions and accepted-answer overlaps. No review flags changed during this audit. The [integration contract](M3_INTEGRATION_CONTRACT.md) explains how curated gates avoid pending segments.
