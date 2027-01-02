/// Public Supabase endpoint configuration for *The Tiger, Kid, and Elephant*.
///
/// Only the public project URL and publishable API key (`sb_publishable_...`)
/// are referenced here. Row-Level Security (RLS) in PostgreSQL restricts
/// anonymous clients strictly to `SELECT` on `status = 'published'` levels.
/// Never place `service_role` or admin passwords in client code.
class SupabaseConfig {
  const SupabaseConfig({
    this.url = defaultUrl,
    this.publishableKey = defaultPublishableKey,
    this.storageBucket = defaultStorageBucket,
  });

  static const String defaultUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://vmvtcmrydcdntyjouwkr.supabase.co',
  );

  static const String defaultPublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_ZVHBipYp_cGEmGWyu4uN0Q_GD_TeBx5',
  );

  static const String defaultStorageBucket = 'published-levels';

  final String url;
  final String publishableKey;
  final String storageBucket;

  bool get isConfigured =>
      url.trim().startsWith('https://') && publishableKey.trim().isNotEmpty;

  Uri restUri(String path, [Map<String, String>? queryParameters]) {
    final base = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    return Uri.parse('$base/rest/v1/$path').replace(
      queryParameters: queryParameters == null || queryParameters.isEmpty
          ? null
          : queryParameters,
    );
  }

  Uri authUri(String path) {
    final base = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    return Uri.parse('$base/auth/v1/$path');
  }

  Uri storagePublicUri(String objectPath) {
    final base = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    final clean = objectPath.startsWith('/')
        ? objectPath.substring(1)
        : objectPath;
    return Uri.parse('$base/storage/v1/object/public/$storageBucket/$clean');
  }

  Uri storageObjectUri(String objectPath) {
    final base = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    final clean = objectPath.startsWith('/')
        ? objectPath.substring(1)
        : objectPath;
    return Uri.parse('$base/storage/v1/object/$storageBucket/$clean');
  }
}
