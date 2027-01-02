import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../gameplay/config/level_config.dart';
import '../../gameplay/level_theme.dart';
import '../../gameplay/maze_brush.dart';
import '../../gameplay/maze_skin.dart';
import '../../khmer_puzzle/integration/puzzle_assignment.dart';
import '../../khmer_puzzle/models/puzzle_enums.dart';
import '../../khmer_puzzle/models/vocabulary_item.dart';
import '../../khmer_puzzle/services/puzzle_difficulty_service.dart';

/// Supported schema version for [LevelPackage] JSON envelopes.
const int currentLevelPackageSchemaVersion = 1;

/// Lifecycle state of a level version in the Admin Dashboard and backend.
enum LevelPublicationStatus {
  draft,
  published,
  unpublished,
  archived;

  static LevelPublicationStatus fromString(String raw) {
    final normalized = raw.trim().toLowerCase();
    return LevelPublicationStatus.values.firstWhere(
      (value) => value.name == normalized,
      orElse: () => throw FormatException('Unknown publication status "$raw".'),
    );
  }
}

/// Configurable score parameters for a level attempt.
class LevelScoreSettings {
  const LevelScoreSettings({
    this.basePointsPerGate = 100,
    this.retryPenalty = 20,
    this.perfectBonus = 10,
  });

  final int basePointsPerGate;
  final int retryPenalty;
  final int perfectBonus;

  factory LevelScoreSettings.forDifficulty(PuzzleDifficulty difficulty) {
    return switch (difficulty) {
      PuzzleDifficulty.easy => const LevelScoreSettings(
        basePointsPerGate: 100,
        retryPenalty: 15,
        perfectBonus: 10,
      ),
      PuzzleDifficulty.medium => const LevelScoreSettings(
        basePointsPerGate: 150,
        retryPenalty: 20,
        perfectBonus: 10,
      ),
      PuzzleDifficulty.hard => const LevelScoreSettings(
        basePointsPerGate: 200,
        retryPenalty: 25,
        perfectBonus: 20,
      ),
    };
  }

  factory LevelScoreSettings.fromJson(Map<String, dynamic> json) {
    int readNonNegative(String key, int fallback) {
      final value = json[key];
      if (value == null) return fallback;
      if (value is! int || value < 0) {
        throw FormatException('"$key" must be a non-negative integer.');
      }
      return value;
    }

    return LevelScoreSettings(
      basePointsPerGate: readNonNegative('basePointsPerGate', 100),
      retryPenalty: readNonNegative('retryPenalty', 20),
      perfectBonus: readNonNegative('perfectBonus', 10),
    );
  }

  Map<String, dynamic> toJson() => {
    'basePointsPerGate': basePointsPerGate,
    'retryPenalty': retryPenalty,
    'perfectBonus': perfectBonus,
  };
}

/// Visual theme, skin, background, and tile asset references for a level.
class LevelVisualConfig {
  const LevelVisualConfig({
    this.skin = 'none',
    this.theme = 'classic',
    this.backgroundAsset =
        'assets/images/backgrounds/angkor_temple_maze_bg.jpg',
    this.hintKm = '',
    this.hintEn = '',
    this.tileAssets = const {},
    this.brushImages = const {},
  });

  /// Optional [MazeSkin] name (`hall`, `lake`, `temple`, or `none`).
  final String skin;

  /// [LevelTheme] name (`classic`, `jungle`, `temple`).
  final String theme;

  /// Bundled or cached relative asset path for the screen background.
  final String backgroundAsset;

  /// Optional Khmer gameplay hint shown in the HUD tray.
  final String hintKm;

  /// Optional English gameplay hint shown in the HUD tray.
  final String hintEn;

  /// Symbolic tile role (`floor`, `wallPrimary`, etc.) to relative asset path.
  final Map<String, String> tileAssets;
  final Map<MazeBrushTool, BrushImage> brushImages;

  MazeSkin? get resolvedSkin => switch (skin) {
    'hall' => MazeSkin.hall,
    'lake' => MazeSkin.lake,
    'temple' => MazeSkin.temple,
    _ => null,
  };

  LevelTheme get resolvedTheme => switch (theme) {
    'jungle' => LevelTheme.jungle,
    'temple' => LevelTheme.temple,
    _ => LevelTheme.classic,
  };

  factory LevelVisualConfig.defaultsForLevel(int levelNumber) {
    final mazeSkin = MazeSkin.forLevel(levelNumber);
    final levelId = 'level_${levelNumber.toString().padLeft(2, '0')}';
    final levelTheme = LevelTheme.forLevel(levelId);
    if (mazeSkin != null) {
      return LevelVisualConfig(
        skin: mazeSkin.name,
        theme: levelTheme.name,
        backgroundAsset: mazeSkin.background,
        hintKm: mazeSkin.hintKm,
        hintEn: mazeSkin.hintEn,
        tileAssets: {
          for (final (index, tile) in mazeSkin.tiles.indexed)
            'tile_$index': '${MazeSkin.artPrefix}$tile.png',
        },
      );
    }
    return LevelVisualConfig(
      skin: 'none',
      theme: levelTheme.name,
      backgroundAsset: levelNumber >= 1 && levelNumber <= 5
          ? 'assets/images/backgrounds/scene_$levelNumber.webp'
          : 'assets/images/backgrounds/angkor_temple_maze_bg.jpg',
    );
  }

  factory LevelVisualConfig.fromJson(Map<String, dynamic> json) {
    final rawTiles = json['tileAssets'];
    final tiles = <String, String>{};
    if (rawTiles != null) {
      if (rawTiles is! Map) {
        throw const FormatException('"tileAssets" must be an object.');
      }
      for (final entry in rawTiles.entries) {
        if (entry.key is! String || entry.value is! String) {
          throw const FormatException(
            '"tileAssets" keys and values must be strings.',
          );
        }
        tiles[(entry.key as String).trim()] = (entry.value as String).trim();
      }
    }
    return LevelVisualConfig(
      skin: (json['skin'] as String? ?? 'none').trim(),
      theme: (json['theme'] as String? ?? 'classic').trim(),
      backgroundAsset:
          (json['backgroundAsset'] as String? ??
                  'assets/images/backgrounds/angkor_temple_maze_bg.jpg')
              .trim(),
      hintKm: (json['hintKm'] as String? ?? '').trim(),
      hintEn: (json['hintEn'] as String? ?? '').trim(),
      tileAssets: Map.unmodifiable(tiles),
      brushImages: BrushImage.parse(json['brushImages']),
    );
  }

  Map<String, dynamic> toJson() => {
    'skin': skin,
    'theme': theme,
    'backgroundAsset': backgroundAsset,
    'hintKm': hintKm,
    'hintEn': hintEn,
    'tileAssets': tileAssets,
    // Omit absent overrides so existing package checksums remain unchanged.
    if (brushImages.isNotEmpty)
      'brushImages': {
        for (final entry in brushImages.entries)
          entry.key.name: entry.value.encoded,
      },
  };
}

/// Optional remote image/audio file required by a published [LevelPackage].
class RemoteAssetRef {
  const RemoteAssetRef({
    required this.relativePath,
    required this.downloadUrl,
    required this.sha256,
    required this.byteLength,
  });

  final String relativePath;
  final String downloadUrl;
  final String sha256;
  final int byteLength;

  factory RemoteAssetRef.fromJson(Map<String, dynamic> json) {
    final relativePath = (json['relativePath'] as String? ?? '').trim();
    final downloadUrl = (json['downloadUrl'] as String? ?? '').trim();
    final sha256 = (json['sha256'] as String? ?? '').trim().toLowerCase();
    final byteLength = json['byteLength'];
    if (relativePath.isEmpty || downloadUrl.isEmpty) {
      throw const FormatException(
        'RemoteAssetRef requires non-empty "relativePath" and "downloadUrl".',
      );
    }
    if (byteLength is! int || byteLength <= 0) {
      throw const FormatException(
        'RemoteAssetRef "byteLength" must be a positive integer.',
      );
    }
    return RemoteAssetRef(
      relativePath: relativePath,
      downloadUrl: downloadUrl,
      sha256: sha256,
      byteLength: byteLength,
    );
  }

  Map<String, dynamic> toJson() => {
    'relativePath': relativePath,
    'downloadUrl': downloadUrl,
    'sha256': sha256,
    'byteLength': byteLength,
  };
}

/// Gameplay, scoring, and presentation metadata for a [LevelPackage].
class LevelMetadata {
  const LevelMetadata({
    this.descriptionKm = '',
    this.descriptionEn = '',
    this.difficulty = PuzzleDifficulty.easy,
    this.initialLives = 1,
    this.scoreSettings = const LevelScoreSettings(),
    this.visual = const LevelVisualConfig(),
    this.requiredRemoteAssets = const [],
  });

  final String descriptionKm;
  final String descriptionEn;
  final PuzzleDifficulty difficulty;
  final int initialLives;
  final LevelScoreSettings scoreSettings;
  final LevelVisualConfig visual;
  final List<RemoteAssetRef> requiredRemoteAssets;

  factory LevelMetadata.fromJson(Map<String, dynamic> json) {
    final initialLives = json['initialLives'] ?? 1;
    if (initialLives is! int || initialLives < 1 || initialLives > 9) {
      throw const FormatException(
        '"initialLives" must be an integer between 1 and 9.',
      );
    }
    final rawAssets = json['requiredRemoteAssets'] as List? ?? const [];
    final rawScore = json['scoreSettings'];
    final rawVisual = json['visual'];
    final difficulty = PuzzleDifficulty.fromString(
      (json['difficulty'] as String? ?? 'easy').trim(),
    );
    return LevelMetadata(
      descriptionKm: (json['descriptionKm'] as String? ?? '').trim(),
      descriptionEn: (json['descriptionEn'] as String? ?? '').trim(),
      difficulty: difficulty,
      initialLives: initialLives,
      scoreSettings: rawScore is Map<String, dynamic>
          ? LevelScoreSettings.fromJson(rawScore)
          : LevelScoreSettings.forDifficulty(difficulty),
      visual: rawVisual is Map<String, dynamic>
          ? LevelVisualConfig.fromJson(rawVisual)
          : const LevelVisualConfig(),
      requiredRemoteAssets: List.unmodifiable([
        for (final item in rawAssets)
          RemoteAssetRef.fromJson(Map<String, dynamic>.from(item as Map)),
      ]),
    );
  }

  Map<String, dynamic> toJson() => {
    'descriptionKm': descriptionKm,
    'descriptionEn': descriptionEn,
    'difficulty': difficulty.name,
    'initialLives': initialLives,
    'scoreSettings': scoreSettings.toJson(),
    'visual': visual.toJson(),
    'requiredRemoteAssets': [
      for (final asset in requiredRemoteAssets) asset.toJson(),
    ],
  };
}

/// Complete versioned level bundle shared between the Admin Dashboard,
/// Supabase backend, and Android offline level cache.
class LevelPackage {
  const LevelPackage({
    this.schemaVersion = currentLevelPackageSchemaVersion,
    required this.levelId,
    required this.version,
    required this.status,
    this.publishedAt,
    this.releaseNotes = '',
    required this.metadata,
    required this.maze,
    required this.gateAssignments,
    this.customVocabulary = const [],
  });

  final int schemaVersion;
  final String levelId;
  final int version;
  final LevelPublicationStatus status;
  final DateTime? publishedAt;
  final String releaseNotes;
  final LevelMetadata metadata;
  final LevelConfig maze;
  final List<PuzzleAssignment> gateAssignments;
  final List<VocabularyItem> customVocabulary;

  /// Wraps an existing bundled [LevelConfig] into an editable [LevelPackage].
  factory LevelPackage.fromBundledLevel({
    required String levelId,
    required LevelConfig maze,
    PuzzleDifficultyService difficultyService = const PuzzleDifficultyService(),
    int version = 1,
    LevelPublicationStatus status = LevelPublicationStatus.published,
  }) {
    final difficulty = difficultyService.resolveDifficultyForLevel(levelId);
    var assignments = difficultyService.getAssignedQuestionsForLevel(levelId);
    if (assignments.isEmpty) {
      assignments = [
        for (final (index, gate) in maze.puzzleGates.indexed)
          PuzzleAssignment(
            levelId: levelId,
            gateId: gate.gateId,
            order: index + 1,
            puzzleType: PuzzleType.wordMatching,
            difficulty: difficulty,
            category: 'animals',
          ),
      ];
    }
    return LevelPackage(
      levelId: levelId,
      version: version,
      status: status,
      metadata: LevelMetadata(
        descriptionKm: maze.levelNameKm,
        descriptionEn: maze.levelNameEn,
        difficulty: difficulty,
        initialLives: 1,
        scoreSettings: LevelScoreSettings.forDifficulty(difficulty),
        visual: LevelVisualConfig.defaultsForLevel(maze.levelNumber),
      ),
      maze: maze,
      gateAssignments: List.unmodifiable(assignments),
    );
  }

  factory LevelPackage.fromJsonString(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('LevelPackage is not valid JSON: $error');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('LevelPackage root must be a JSON object.');
    }
    return LevelPackage.fromJson(decoded);
  }

  factory LevelPackage.fromJson(Map<String, dynamic> json) {
    final schemaVersion = json['schemaVersion'];
    if (schemaVersion is! int) {
      throw const FormatException('"schemaVersion" must be an integer.');
    }
    final levelId = json['levelId'];
    if (levelId is! String || levelId.trim().isEmpty) {
      throw const FormatException('"levelId" must be a non-empty string.');
    }
    final version = json['version'];
    if (version is! int || version < 1) {
      throw const FormatException('"version" must be a positive integer.');
    }
    final statusRaw = json['status'];
    if (statusRaw is! String) {
      throw const FormatException('"status" must be a string.');
    }
    final publishedAtRaw = json['publishedAt'];
    final DateTime? publishedAt;
    if (publishedAtRaw == null ||
        (publishedAtRaw is String && publishedAtRaw.trim().isEmpty)) {
      publishedAt = null;
    } else if (publishedAtRaw is String) {
      publishedAt = DateTime.parse(publishedAtRaw).toUtc();
    } else {
      throw const FormatException(
        '"publishedAt" must be an ISO-8601 string or null.',
      );
    }

    final rawMetadata = json['metadata'];
    if (rawMetadata is! Map) {
      throw const FormatException('"metadata" must be a JSON object.');
    }
    final rawMaze = json['maze'];
    if (rawMaze is! Map) {
      throw const FormatException('"maze" must be a JSON object.');
    }
    final rawAssignments = json['gateAssignments'];
    if (rawAssignments is! List) {
      throw const FormatException('"gateAssignments" must be a JSON array.');
    }
    final rawVocabulary = json['customVocabulary'] as List? ?? const [];

    return LevelPackage(
      schemaVersion: schemaVersion,
      levelId: levelId.trim(),
      version: version,
      status: LevelPublicationStatus.fromString(statusRaw),
      publishedAt: publishedAt,
      releaseNotes: (json['releaseNotes'] as String? ?? '').trim(),
      metadata: LevelMetadata.fromJson(Map<String, dynamic>.from(rawMetadata)),
      maze: LevelConfig.fromJson(Map<String, dynamic>.from(rawMaze)),
      gateAssignments: List.unmodifiable([
        for (final entry in rawAssignments)
          PuzzleAssignment.fromJson(Map<String, dynamic>.from(entry as Map)),
      ]),
      customVocabulary: List.unmodifiable([
        for (final entry in rawVocabulary)
          VocabularyItem.fromJson(Map<String, dynamic>.from(entry as Map)),
      ]),
    );
  }

  LevelPackage copyWith({
    int? schemaVersion,
    String? levelId,
    int? version,
    LevelPublicationStatus? status,
    DateTime? publishedAt,
    String? releaseNotes,
    LevelMetadata? metadata,
    LevelConfig? maze,
    List<PuzzleAssignment>? gateAssignments,
    List<VocabularyItem>? customVocabulary,
  }) {
    return LevelPackage(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      levelId: levelId ?? this.levelId,
      version: version ?? this.version,
      status: status ?? this.status,
      publishedAt: publishedAt ?? this.publishedAt,
      releaseNotes: releaseNotes ?? this.releaseNotes,
      metadata: metadata ?? this.metadata,
      maze: maze ?? this.maze,
      gateAssignments: gateAssignments ?? this.gateAssignments,
      customVocabulary: customVocabulary ?? this.customVocabulary,
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'levelId': levelId,
    'version': version,
    'status': status.name,
    'publishedAt': publishedAt?.toUtc().toIso8601String(),
    'releaseNotes': releaseNotes,
    'metadata': metadata.toJson(),
    'maze': maze.toJson(),
    'gateAssignments': [for (final gate in gateAssignments) gate.toJson()],
    'customVocabulary': [for (final item in customVocabulary) item.toJson()],
  };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Deterministic canonical JSON string (lexicographically sorted object keys)
  /// used for reproducible SHA-256 integrity hashing across Web, Postgres, and Android.
  String toCanonicalJson() => jsonEncode(_canonicalize(toJson()));

  /// Computes the lowercase 64-character hex SHA-256 digest of [toCanonicalJson].
  String computeSha256() =>
      sha256.convert(utf8.encode(toCanonicalJson())).toString();

  static Object? _canonicalize(Object? value) {
    if (value is Map) {
      final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
      return <String, Object?>{
        for (final key in sortedKeys) key: _canonicalize(value[key]),
      };
    }
    if (value is List) {
      return [for (final item in value) _canonicalize(item)];
    }
    return value;
  }
}
