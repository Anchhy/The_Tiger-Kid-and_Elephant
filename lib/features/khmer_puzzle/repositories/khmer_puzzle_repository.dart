import '../data/khmer_vocabulary_loader.dart';
import '../models/puzzle_enums.dart';
import '../models/vocabulary_item.dart';

/// Filter options for selecting suitable vocabulary entries for a puzzle.
class VocabularyQuery {
  const VocabularyQuery({
    this.difficulty,
    this.category,
    this.onlyVerifiedSpelling = false,
    this.onlyVerifiedMeaning = false,
    this.onlyVerifiedSyllables = false,
    this.requireImage = false,
    this.requireMultiSyllable = false,
  });

  final PuzzleDifficulty? difficulty;
  final String? category;
  final bool onlyVerifiedSpelling;
  final bool onlyVerifiedMeaning;
  final bool onlyVerifiedSyllables;
  final bool requireImage;
  final bool requireMultiSyllable;
}

/// Provides cached and filtered Khmer vocabulary data to puzzle generators.
class KhmerPuzzleRepository {
  KhmerPuzzleRepository({KhmerVocabularyLoader? loader})
    : _loader = loader ?? KhmerVocabularyLoader(),
      _seedItems = null;

  /// Creates a repository backed by an in-memory [items] list (used for validation dry-runs).
  KhmerPuzzleRepository.fromItems(List<VocabularyItem> items)
    : _loader = KhmerVocabularyLoader(),
      _seedItems = List<VocabularyItem>.unmodifiable(items);

  final KhmerVocabularyLoader _loader;
  final List<VocabularyItem>? _seedItems;
  List<VocabularyItem>? _baseItems;
  final Map<String, VocabularyItem> _customOverrides = {};

  /// Overlays or adds custom vocabulary entries from downloaded [LevelPackage]s.
  void upsertCustomVocabulary(Iterable<VocabularyItem> items) {
    for (final item in items) {
      _customOverrides[item.id] = item;
    }
  }

  /// Removes all custom OTA vocabulary overrides, restoring bundled vocabulary only.
  void clearCustomVocabulary() {
    _customOverrides.clear();
  }

  /// Returns all vocabulary items, merging any active OTA overrides over bundled JSON.
  Future<List<VocabularyItem>> getAllVocabulary() async {
    _baseItems ??= _seedItems ?? await _loader.loadVocabulary();
    if (_customOverrides.isEmpty) {
      return List<VocabularyItem>.unmodifiable(_baseItems!);
    }
    final merged = <VocabularyItem>[];
    final overridden = <String>{};
    for (final item in _baseItems!) {
      final replacement = _customOverrides[item.id];
      if (replacement != null) {
        merged.add(replacement);
        overridden.add(item.id);
      } else {
        merged.add(item);
      }
    }
    for (final entry in _customOverrides.entries) {
      if (!overridden.contains(entry.key)) {
        merged.add(entry.value);
      }
    }
    return List<VocabularyItem>.unmodifiable(merged);
  }

  /// Returns vocabulary items matching the given [query] rules.
  Future<List<VocabularyItem>> queryVocabulary(VocabularyQuery query) async {
    final items = await getAllVocabulary();
    final targetCategory = query.category?.trim().toLowerCase();

    return items
        .where((item) {
          if (query.difficulty != null && item.difficulty != query.difficulty) {
            return false;
          }
          if (targetCategory != null &&
              targetCategory.isNotEmpty &&
              item.category.toLowerCase() != targetCategory) {
            return false;
          }
          if (query.onlyVerifiedSpelling &&
              !item.verification.isSpellingVerified) {
            return false;
          }
          if (query.onlyVerifiedMeaning &&
              !item.verification.isMeaningVerified) {
            return false;
          }
          if (query.onlyVerifiedSyllables &&
              !item.verification.areSyllablesVerified) {
            return false;
          }
          if (query.requireImage && !item.hasImage) {
            return false;
          }
          if (query.requireMultiSyllable && !item.supportsSyllableOrdering) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  /// Returns vocabulary items filtered by [difficulty].
  Future<List<VocabularyItem>> getVocabularyByDifficulty(
    PuzzleDifficulty difficulty,
  ) {
    return queryVocabulary(VocabularyQuery(difficulty: difficulty));
  }

  /// Returns vocabulary items filtered by [category].
  Future<List<VocabularyItem>> getVocabularyByCategory(String category) {
    return queryVocabulary(VocabularyQuery(category: category));
  }

  /// Returns vocabulary items for [difficulty] that have 2+ syllable segments.
  Future<List<VocabularyItem>> getSyllableOrderingVocabulary(
    PuzzleDifficulty difficulty, {
    bool requireVerifiedSyllables = false,
  }) {
    return queryVocabulary(
      VocabularyQuery(
        difficulty: difficulty,
        requireMultiSyllable: true,
        onlyVerifiedSyllables: requireVerifiedSyllables,
      ),
    );
  }

  /// Looks up a single vocabulary item by [id], or `null` if not found.
  Future<VocabularyItem?> findById(String id) async {
    final items = await getAllVocabulary();
    for (final item in items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  /// Looks up a single vocabulary item by [id], throwing [StateError] if missing.
  Future<VocabularyItem> getByIdOrThrow(String id) async {
    final item = await findById(id);
    if (item == null) {
      throw StateError('Vocabulary item "$id" was not found.');
    }
    return item;
  }

  /// Clears the in-memory cache so the next query reloads from JSON.
  void clearCache() {
    _baseItems = null;
  }
}
