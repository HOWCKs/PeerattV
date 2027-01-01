import '../models/rede_canais_channel.dart';

/// Resolves and validates the official RedeCanais player used by the in-app
/// playback fallback. No external browser or third-party player is involved.
class RedeCanaisPlayerUrl {
  const RedeCanaisPlayerUrl._();

  static Uri? forChannel(RedeCanaisChannel channel) {
    final candidate = [channel.iframeUrl, channel.pageUrl]
        .whereType<String>()
        .firstWhere((value) => value.trim().isNotEmpty, orElse: () => '');
    if (candidate.isEmpty) return null;

    var uri = Uri.tryParse(candidate);
    if (uri != null && !uri.hasScheme) {
      final page = Uri.tryParse(channel.pageUrl);
      if (page != null) uri = page.resolveUri(uri);
    }
    if (uri == null || !isOfficialUri(uri)) return null;
    return uri;
  }

  static bool isOfficialUri(Uri uri) {
    if (uri.scheme != 'https' || uri.userInfo.isNotEmpty) return false;
    final host = uri.host.toLowerCase();
    return host == 'redecanais.am' || host.endsWith('.redecanais.am');
  }
}
