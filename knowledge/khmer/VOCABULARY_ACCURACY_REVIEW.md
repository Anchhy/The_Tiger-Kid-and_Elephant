# T122 · Khmer vocabulary and answer accuracy

The [runtime audit](DATA_VALIDATION_REPORT.md) covers all 65 game records. Existing spelling and meaning flags remain in place. This review did not certify pronunciation, change the JSON or approve any example sentences.

## Answer and clue checks

- All 65 primary English labels are distinct. The 113 stored accepted strings reduce to 109 distinct values after case and whitespace normalization. Only `father` and `dad` share “Father” and “Dad”, and only `grandfather` and `ta` share “Grandfather” and “Grandpa”. Keeping the aliases preserves existing answers. The generator rejects competing entries in either language, and picture distractors exclude the same image path.
- All 65 definitions are distinct, use Khmer text without Latin letters and differ from their headwords. The apparent តា in ម្តាយ belongs to a subscript cluster. A substring ban would flag a valid definition. Each entry has three distinct clues, checked against its Khmer answer and whole English answers. A teacher should confirm the progression and the breadth of accepted answers such as “Puppy” for ឆ្កែ and “Kitten” for ឆ្មា.
- Keep the compound meanings “River Water” for ទឹកទន្លេ and “Rainwater” for ទឹកភ្លៀង. Review possible regional readings of ក្រូចឆ្មារ (“Lemon” and “Lime”) with the teacher. See the [bilingual food list](https://elibrary.maff.gov.kh/assets/files/books/4aaf20d6e017e700ed3bb58e023a212f1596681506.pdf#page=78).
- The 21 formation banks include 15 two-tile words and six three-tile words. Across 540 full-length permutations, exactly one arrangement per bank forms the answer. A dependent vowel can be a formation tile after the onset. A syllable segment cannot start with one. Keep Coeng and its following letter in the same cluster. See [Unicode Technical Note 61](https://www.unicode.org/notes/tn61/).
- `answer_accuracy_test.dart` exercises every target, accepted answers, other Khmer headwords, malformed submissions and 72 seeded matching rounds across both languages. `vocabulary_dataset_test.dart` checks the release counts, text and decoded assets. File decoding cannot establish that an image teaches the intended meaning. Recheck the forest, environment, country and wooden bridge illustrations with learners.

## Teacher review queue

All 11 lists below reconstruct the printed word. The separators show existing stored parts. Dictionary pronunciations and compound glosses are useful cross-checks, but a Cambodian educator must confirm that the parts are appropriate for the classroom. Keep `verification.syllables` at `needs_review` for each until then.

| ID | Stored parts | Review focus |
| --- | --- | --- |
| father | ឪ · ពុក | Confirm the [independent vowel onset](https://en.wiktionary.org/wiki/ឪពុក) as a separate teaching unit. |
| frog | កង្កែប | The [spoken boundary](https://en.wiktionary.org/wiki/កង្កែប) crosses the written ង្ក cluster. Keep the whole form intact. |
| chair | កៅ · អី | Confirm the [second onset](https://en.wiktionary.org/wiki/កៅអី) and vowel placement. |
| car | រថ · យន្ត | Check [compound pronunciation](https://en.wiktionary.org/wiki/រថយន្ត) and keep ន្ត intact. |
| teacher | គ្រូ · បង្រៀន | [Spoken syllables](https://en.wiktionary.org/wiki/គ្រូបង្រៀន) and the two stored parts differ. Preserve ង្រ. |
| student | សិស្ស · សា · លា | Confirm the [school student compound](https://sealang.net/api/api.pl?query=សាលា&service=dictionary) and final ស្ស of the first part. |
| pen | ដង · ប៉ាក · កា | Check the internal boundary in the [borrowed pen term](https://kaikki.org/dictionary/Khmer/meaning/ដ/ដង/ដងប៉ាកកា.html). |
| bus | រថ · យន្ត · ក្រុង | Check consistency with car and the final cluster in the [bus lesson](https://digital-library.cloudnet.com.kh/storage/media_files/AO5NFnk0LxbReyHrGKXGDQysQKc9GBLJNEFqymKn.pdf#page=196). |
| clock | នា · ឡិ · កា | Review the [middle vowel variants](https://en.wiktionary.org/wiki/នាឡិកា) before approving. |
| crown | ម · កុដ | Confirm how to teach the [initial reduced syllable](https://en.wiktionary.org/wiki/មកុដ). |
| lamp | ចង្កៀង · ប្រេង | Check the [oil lamp compound](https://wikilanguages.net/Khmer/lamp.html) without breaking ង្ក or ប្រ. |

All 65 `exampleKm` fields still require review. Confirm natural grammar, age suitability, register and context against the runtime ID. In particular, check planting terminology in `corn`, the phrasing in `car` and the distinction between pollen and nectar in `honeybee`. Review the associated definition, educational note and hints together. Record the source or educator decision before changing a flag, then rerun the dataset and gate tests.
