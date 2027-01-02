import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/supabase_config.dart';

/// Lightweight row returned by `public.published_levels_manifest`.
class RemoteLevelManifestEntry {
  const RemoteLevelManifestEntry({
    required this.levelId,
    required this.sortOrder,
    required this.titleEn,
    required this.titleKm,
    required this.version,
    required this.sha256Checksum,
    this.storagePath,
    this.releaseNotes = '',
    this.publishedAt,
    this.difficulty = 'easy',
    this.gateCount = 3,
  });

  final String levelId;
  final int sortOrder;
  final String titleEn;
  final String titleKm;
  final int version;
  final String sha256Checksum;
  final String? storagePath;
  final String releaseNotes;
  final DateTime? publishedAt;
  final String difficulty;
  final int gateCount;

  factory RemoteLevelManifestEntry.fromJson(Map<String, dynamic> json) {
    final publishedRaw = json['published_at'];
    return RemoteLevelManifestEntry(
      levelId: (json['level_id'] as String).trim(),
      sortOrder: json['sort_order'] as int,
      titleEn: (json['title_en'] as String? ?? '').trim(),
      titleKm: (json['title_km'] as String? ?? '').trim(),
      version: json['version'] as int,
      sha256Checksum: (json['sha256_checksum'] as String).trim().toLowerCase(),
      storagePath: (json['storage_path'] as String?)?.trim(),
      releaseNotes: (json['release_notes'] as String? ?? '').trim(),
      publishedAt: publishedRaw is String && publishedRaw.isNotEmpty
          ? DateTime.tryParse(publishedRaw)?.toUtc()
          : null,
      difficulty: (json['difficulty'] as String? ?? 'easy').trim(),
      gateCount: (json['gate_count'] as num?)?.toInt() ?? 3,
    );
  }
}

typedef DownloadBytesProgress =
    void Function(int receivedBytes, int? totalBytes);

/// Transport interface for fetching published level manifests, JSON packages,
/// and optional remote image/audio assets.
abstract interface class RemoteLevelClient {
  Future<List<RemoteLevelManifestEntry>> fetchPublishedManifest();

  Future<String> downloadLevelPackageJson(
    RemoteLevelManifestEntry entry, {
    DownloadBytesProgress? onProgress,
  });

  Future<Uint8List> downloadAssetBytes(
    String httpsUrl, {
    required int maxBytes,
    DownloadBytesProgress? onProgress,
  });
}

/// Pure-Dart HTTPS client talking to Supabase PostgREST and Storage.
class SupabaseRemoteLevelClient implements RemoteLevelClient {
  SupabaseRemoteLevelClient({
    this.config = const SupabaseConfig(),
    http.Client? httpClient,
    this.manifestTimeout = const Duration(seconds: 6),
    this.downloadTimeout = const Duration(seconds: 15),
  }) : _client = httpClient ?? http.Client();

  final SupabaseConfig config;
  final http.Client _client;
  final Duration manifestTimeout;
  final Duration downloadTimeout;

  Map<String, String> get _publicHeaders => {
    'apikey': config.publishableKey,
    'Accept': 'application/json',
  };

  @override
  Future<List<RemoteLevelManifestEntry>> fetchPublishedManifest() async {
    if (!config.isConfigured) return const [];
    final uri = config.restUri('published_levels_manifest', {
      'select':
          'level_id,sort_order,title_en,title_km,version,sha256_checksum,storage_path,release_notes,published_at,difficulty,gate_count',
      'order': 'sort_order.asc',
    });
    final response = await _client
        .get(uri, headers: _publicHeaders)
        .timeout(manifestTimeout);
    if (response.statusCode != 200) {
      throw HttpRemoteException(
        statusCode: response.statusCode,
        message: 'Failed to load published level manifest.',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('Manifest response must be a JSON array.');
    }
    return List.unmodifiable([
      for (final row in decoded)
        RemoteLevelManifestEntry.fromJson(
          Map<String, dynamic>.from(row as Map),
        ),
    ]);
  }

  @override
  Future<String> downloadLevelPackageJson(
    RemoteLevelManifestEntry entry, {
    DownloadBytesProgress? onProgress,
  }) async {
    // 1. Prefer public CDN object in `published-levels` Storage when present.
    final storagePath = entry.storagePath;
    if (storagePath != null && storagePath.isNotEmpty) {
      try {
        final bytes = await _streamBytes(
          config.storagePublicUri(storagePath),
          headers: {'apikey': config.publishableKey},
          maxBytes: 512 * 1024,
          onProgress: onProgress,
        );
        return utf8.decode(bytes);
      } catch (_) {
        // Fall back to PostgREST `level_versions` query if CDN file is absent.
      }
    }

    // 2. Fetch `package_json` directly from `public.level_versions`.
    final uri = config.restUri('level_versions', {
      'level_id': 'eq.${entry.levelId}',
      'version': 'eq.${entry.version}',
      'select': 'package_json',
      'limit': '1',
    });
    final bytes = await _streamBytes(
      uri,
      headers: _publicHeaders,
      maxBytes: 600 * 1024,
      onProgress: onProgress,
    );
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! List || decoded.isEmpty) {
      throw HttpRemoteException(
        statusCode: 404,
        message:
            'Published version ${entry.version} of ${entry.levelId} not found.',
      );
    }
    final first = decoded.first;
    if (first is! Map || first['package_json'] is! Map) {
      throw const FormatException('Malformed package_json payload.');
    }
    return jsonEncode(first['package_json']);
  }

  @override
  Future<Uint8List> downloadAssetBytes(
    String httpsUrl, {
    required int maxBytes,
    DownloadBytesProgress? onProgress,
  }) async {
    final uri = Uri.tryParse(httpsUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw FormatException('Refusing non-HTTPS asset URL: "$httpsUrl"');
    }
    return _streamBytes(
      uri,
      headers: const {},
      maxBytes: maxBytes,
      onProgress: onProgress,
    );
  }

  Future<Uint8List> _streamBytes(
    Uri uri, {
    required Map<String, String> headers,
    required int maxBytes,
    DownloadBytesProgress? onProgress,
  }) async {
    final request = http.Request('GET', uri)..headers.addAll(headers);
    final streamed = await _client.send(request).timeout(downloadTimeout);
    if (streamed.statusCode != 200) {
      throw HttpRemoteException(
        statusCode: streamed.statusCode,
        message: 'HTTP ${streamed.statusCode} while downloading $uri',
      );
    }
    final total = streamed.contentLength;
    if (total != null && total > maxBytes) {
      throw FormatException(
        'Remote payload ($total bytes) exceeds limit ($maxBytes bytes).',
      );
    }
    final builder = BytesBuilder(copy: false);
    var received = 0;
    await for (final chunk in streamed.stream.timeout(downloadTimeout)) {
      received += chunk.length;
      if (received > maxBytes) {
        throw FormatException(
          'Remote stream exceeded limit ($maxBytes bytes).',
        );
      }
      builder.add(chunk);
      onProgress?.call(received, total);
    }
    return builder.takeBytes();
  }
}

class HttpRemoteException implements Exception {
  const HttpRemoteException({required this.statusCode, required this.message});

  final int statusCode;
  final String message;

  @override
  String toString() => 'HttpRemoteException($statusCode): $message';
}
