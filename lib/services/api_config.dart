class ApiConfig {
  static const String defaultIptvBaseUrl = 'https://iptv-org.github.io/api';

  /// Overrides the metadata API origin at build time.
  ///
  /// Example for the Cloudflare Worker:
  /// `--dart-define=API_BASE_URL=https://peerattv-api.workers.dev/api/iptv`
  static const String iptvBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://iptv-org.github.io/api',
  );

  static String normalizeIptvBaseUrl(String? value) {
    final candidate = value == null || value.trim().isEmpty
        ? defaultIptvBaseUrl
        : value.trim();
    final normalized = candidate.replaceAll(RegExp(r'/+$'), '');
    return normalized.isEmpty ? defaultIptvBaseUrl : normalized;
  }
}
