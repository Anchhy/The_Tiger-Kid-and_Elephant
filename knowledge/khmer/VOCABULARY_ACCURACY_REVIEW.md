# T91 · Khmer vocabulary and answer accuracy

Reviewed on 15 December 2026 for M3 by inspecting the bundled data, rendering the referenced images, running the validator and exercising the puzzle engine. The baseline was `origin/main` at `0bbf141` with T89 included.

## Results

| Check | Finding |
| --- | --- |
| Runtime validator | 65 valid records, 0 errors, 76 review warnings |
| Identity | 65 unique IDs, Khmer words and primary English labels |
| Unicode | The decoded JSON matched its NFC form in Node.js. No U+200B or U+FEFF was found. No broken Coeng sequences were found in the words, segments, formation tiles, definitions or examples. |
| Segments | All 65 lists join exactly to the stored headword. 39 have multiple segments. Stored segments can be compound parts. |
| Short words | All 20 tile sets reconstruct the word. Each has two distinct distractors outside the target tiles. Exactly one ordered selection per bank equals the target across 528 full-length permutations. |
| Meanings | All 65 records retain their existing verified spelling and meaning flags. All 113 stored answer strings passed with case and whitespace variations. Other bundled Khmer words were rejected. |
| Images | All 65 paths resolve to 63 distinct, loadable PNGs. The illustrations were visually checked. |
| Clues | All 195 progressive clues are populated and distinct within each entry. No clue contains its full Khmer answer or a full English alias as a separate word or phrase. |

## Corrections

- The validator previously required research metadata such as `part_of_speech` on every runtime entry. It now recognizes the runtime schema, checks `exampleKm` and tile integrity, and retains the separate research checks for the long-form schema.
- Updated 40 records. Changed ទឹកទន្លេ from “River” to “River Water” and ទឹកភ្លៀង from “Rain” to “Rainwater” with “Rain Water” also accepted. Replaced “Nature Surroundings” with “Surroundings” for បរិស្ថាន. The [SEAlang water entry](https://sealang.net/api/api.pl?query=%E1%9E%91%E1%9E%B9%E1%9E%80&service=dictionary) and [rainwater dictionary entry](https://www.kayahliphu.com/sites/www.kayahliphu.com/files/uploads/English-KayahLi%20dictionary-a.pdf#page=147) support the compound readings. Kept both lemon and lime for ក្រូចឆ្មារ following the [bilingual food list](https://elibrary.maff.gov.kh/assets/files/books/4aaf20d6e017e700ed3bb58e023a212f1596681506.pdf#page=78).
- Revised 42 progressive clues and 7 fallback clues to remove giveaways or improve clarity. Shortened the bicycle definition because it contained កង់. The apparent តា inside ម្តាយ in the grandpa definition is part of a consonant cluster, so the word was left intact.
- No headwords, segment lists, formation tiles, distractors, examples, verification flags or image files were changed. Dependent vowels may be separate tiles after an onset. Coeng must remain with its following letter in the same segment. See [Unicode Khmer encoding structure](https://www.unicode.org/notes/tn61/).

## Answer validation

- Picture matching was tested against every target and each offered choice. The generator excludes alternatives with the same illustration. Word matching was checked across 72 seeded rounds in English and Khmer, including all possible left/right combinations. Entries sharing accepted meanings no longer compete in one round.
- Generated picture and pair IDs omit target IDs. Public choices omit image mappings. Tile prompts use shuffled pieces and retain their intended picture or meaning clues. Correct selections, pair mappings and ordered solutions stay in the engine answer key.
- All four modes reject invalid IDs or tiles, empty or incomplete input, invalid counters and repeated completions. The adapter checks completed pair IDs and awards only a final valid match. An exhausted round gives zero points, stars and coins. A fresh attempt after completion requires a new round.
- All six T89 checkpoints were exercised with correct and incorrect selections. Level 1 uses តា, ដៃ and គោ. Level 2 uses ស្វា, ផ្កាយ and ព្រៃឈើ. Outer whitespace and repeated English spaces are normalized. Internal Khmer characters and marks are preserved.
- Regression coverage is in `answer_accuracy_test.dart`, `services/puzzle_reward_test.dart`, `widgets/puzzle_reward_widget_test.dart` and the M3 integration tests.

## Native teacher review

All **65 examples** remain `needs_review`. Ask a Cambodian teacher to check naturalness, age suitability, the revised bicycle definition and the scope of broader aliases such as “Puppy” for ឆ្កែ or “Kitten” for ឆ្មា. All **11** existing syllable flags remain `needs_review` for `father`, `frog`, `chair`, `car`, `teacher`, `student`, `pen`, `bus`, `clock`, `crown` and `lamp`. Exact reconstruction alone cannot establish pronunciation or certify every headword against Chuon Nath or the [Royal Academy dictionary](https://play.google.com/store/apps/details?id=kh.gov.rac.CNUpDicADR).

The pictures for `father` and `dad` are shared, as are those for `grandfather` and `ta`. Some symbols are approximate, especially the single tree for forest, palm for environment, globe for country and suspension bridge for wooden bridge. Check these with learners before relying on the pictures alone.
