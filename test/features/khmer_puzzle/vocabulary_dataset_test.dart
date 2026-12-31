import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';

class _StringAssetBundle extends CachingAssetBundle {
  _StringAssetBundle(this._content);

  final String _content;

  @override
  Future<ByteData> load(String key) async {
    throw UnimplementedError();
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    return _content;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Khmer vocabulary dataset', () {
    test(
      'loads Khmer words, definitions, examples and intact stored segments',
      () async {
        final loader = KhmerVocabularyLoader();
        final items = await loader.loadVocabulary();

        expect(items, hasLength(65));

        final ids = <String>{};
        final definitions = <String>{};
        final khmerSentence = RegExp(r'^[\u1780-\u17FF ]+$');
        final brokenCoeng = RegExp(r'(^| )\u17D2|\u17D2(?![\u1780-\u17A2])');
        for (final item in items) {
          expect(ids.add(item.id), isTrue, reason: 'Duplicate id: ${item.id}');
          expect(item.englishMeaning.trim(), isNotEmpty);
          expect(item.imagePath, startsWith('assets/images/vocabulary/'));
          expect(definitions.add(item.definitionKm), isTrue, reason: item.id);
          expect(item.definitionKm, isNot(item.khmerWord));
          for (final text in [
            item.khmerWord,
            item.definitionKm,
            item.exampleKm,
          ]) {
            expect(text, matches(khmerSentence), reason: item.id);
            expect(KhmerTextUtils.containsKhmer(text), isTrue, reason: item.id);
            expect(text, isNot(matches(brokenCoeng)), reason: item.id);
          }
          expect(
            KhmerTextUtils.hasValidSyllableSegments(
              item.khmerWord,
              item.syllables,
            ),
            isTrue,
            reason:
                '${item.id} syllables ${item.syllables} do not join to ${item.khmerWord}',
          );
        }
      },
    );

    test('freezes category and tier counts for all 65 records', () async {
      final loader = KhmerVocabularyLoader();
      final items = await loader.loadVocabulary();

      final counts = <String, int>{};
      final categories = <String, int>{};
      for (final item in items) {
        counts.update(item.difficulty.name, (n) => n + 1, ifAbsent: () => 1);
        categories.update(item.category, (n) => n + 1, ifAbsent: () => 1);
      }
      expect(counts, {'easy': 25, 'medium': 20, 'hard': 20});
      expect(categories, {
        'animals': 14,
        'daily_life': 14,
        'education': 7,
        'family': 7,
        'food': 12,
        'nature': 11,
      });
      expect(
        items.where((item) => item.supportsSyllableOrdering),
        hasLength(39),
      );
      expect(
        items.where(
          (item) =>
              item.supportsSyllableOrdering &&
              item.verification.areSyllablesVerified,
        ),
        hasLength(29),
      );
    });

    test('all 65 image references resolve to decodable bundled PNGs', () async {
      final loader = KhmerVocabularyLoader();
      final items = await loader.loadVocabulary();
      final paths = <String>{};
      for (final item in items) {
        final imageId = switch (item.id) {
          'dad' => 'father',
          'ta' => 'grandfather',
          _ => item.id,
        };
        expect(item.imagePath, 'assets/images/vocabulary/$imageId.png');
        if (!paths.add(item.imagePath)) continue;
        final bytes = await rootBundle.load(item.imagePath);
        final png = Uint8List.sublistView(bytes);
        expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10], reason: item.id);
        final codec = await ui.instantiateImageCodec(png);
        try {
          final frame = await codec.getNextFrame();
          final size = frame.image.width * frame.image.height;
          frame.image.dispose();
          expect(size, greaterThan(0), reason: item.id);
        } finally {
          codec.dispose();
        }
      }
      expect(paths, hasLength(63));
    });

    test(
      'all extracted character, UI, reward, level, and categorized assets load cleanly',
      () async {
        expect(
          KhmerPuzzleAssets.categorizedVocabularyPath('tiger'),
          'assets/images/vocabulary/animals/tiger.png',
        );
        expect(
          KhmerPuzzleAssets.categorizedVocabularyPath('boat'),
          'assets/images/vocabulary/transportation/boat.png',
        );
        expect(
          KhmerPuzzleAssets.vocabularyPath('school'),
          'assets/images/vocabulary/school.png',
        );

        for (final assetPath in KhmerPuzzleAssets.allRegisteredImageAssets) {
          final bytes = await rootBundle.load(assetPath);
          expect(
            bytes.lengthInBytes,
            greaterThan(0),
            reason: 'Registered asset $assetPath must exist and be non-empty',
          );
        }
      },
    );

    test('preserves Khmer Unicode on JSON round-trip and alias keys', () {
      final item = VocabularyItem.fromJson({
        'id': 'khmer_001',
        'khmer': 'ដំរី',
        'english': 'Elephant',
        'syllables': ['ដំ', 'រី'],
        'difficulty': 'easy',
        'image': 'assets/images/vocabulary/elephant.png',
        'hint': 'សត្វធំ',
      });

      expect(item.khmerWord, 'ដំរី');
      expect(item.syllables, ['ដំ', 'រី']);
      final serialized = VocabularyItem.fromJson(item.toJson());
      expect(serialized.khmerWord, 'ដំរី');
      expect(serialized.syllables, ['ដំ', 'រី']);
    });

    test(
      'rejects empty, malformed, missing, or invalid Khmer JSON data',
      () async {
        final emptyLoader = KhmerVocabularyLoader(
          assetBundle: _StringAssetBundle('   '),
        );
        await expectLater(emptyLoader.loadVocabulary(), throwsFormatException);

        final nonListLoader = KhmerVocabularyLoader(
          assetBundle: _StringAssetBundle('{"id": "tiger"}'),
        );
        await expectLater(
          nonListLoader.loadVocabulary(),
          throwsFormatException,
        );

        final missingFieldLoader = KhmerVocabularyLoader(
          assetBundle: _StringAssetBundle(
            jsonEncode([
              {
                'id': 'bad',
                'khmerWord': 'ដំរី',
                'syllables': ['ដំ', 'រី'],
                'difficulty': 'easy',
                'imagePath': 'assets/images/vocabulary/elephant.png',
              },
            ]),
          ),
        );
        await expectLater(
          missingFieldLoader.loadVocabulary(),
          throwsFormatException,
        );

        final mismatchedSyllablesLoader = KhmerVocabularyLoader(
          assetBundle: _StringAssetBundle(
            jsonEncode([
              {
                'id': 'bad_syllables',
                'khmerWord': 'ដំរី',
                'syllables': ['ដ', 'រី'],
                'englishMeaning': 'Elephant',
                'difficulty': 'easy',
                'imagePath': 'assets/images/vocabulary/elephant.png',
              },
            ]),
          ),
        );
        await expectLater(
          mismatchedSyllablesLoader.loadVocabulary(),
          throwsFormatException,
        );

        final duplicateIdLoader = KhmerVocabularyLoader(
          assetBundle: _StringAssetBundle(
            jsonEncode([
              {
                'id': 'dup',
                'khmerWord': 'ខ្លា',
                'syllables': ['ខ្លា'],
                'englishMeaning': 'Tiger',
                'difficulty': 'easy',
                'imagePath': 'assets/images/vocabulary/tiger.png',
              },
              {
                'id': 'dup',
                'khmerWord': 'ទឹក',
                'syllables': ['ទឹក'],
                'englishMeaning': 'Water',
                'difficulty': 'easy',
                'imagePath': 'assets/images/vocabulary/water.png',
              },
            ]),
          ),
        );
        await expectLater(
          duplicateIdLoader.loadVocabulary(),
          throwsFormatException,
        );
      },
    );
  });
}
