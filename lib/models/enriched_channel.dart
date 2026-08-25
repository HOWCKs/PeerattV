import 'channel.dart';
import 'stream.dart';

class EnrichedChannel {
  final Channel channel;
  final List<ChannelStream> streams;
  final String? logoUrl;

  EnrichedChannel({
    required this.channel,
    required this.streams,
    this.logoUrl,
  });

  bool get hasStream => streams.isNotEmpty;
  bool get hasHlsStream => streams.any((s) => s.isHls && s.isValidUrl);

  ChannelStream? get bestStream {
    if (streams.isEmpty) return null;
    // Prefer HLS
    final hls = streams.where((s) => s.isHls && s.isValidUrl).toList();
    if (hls.isNotEmpty) {
      // Prefer higher quality if available (heuristic: look for quality string)
      hls.sort((a, b) {
        final qa = _qualityScore(a.quality);
        final qb = _qualityScore(b.quality);
        return qb.compareTo(qa);
      });
      return hls.first;
    }
    // fallback to any valid
    final valid = streams.where((s) => s.isValidUrl).toList();
    return valid.isNotEmpty ? valid.first : null;
  }

  int _qualityScore(String? quality) {
    if (quality == null) return 0;
    final q = quality.toLowerCase();
    if (q.contains('1080') || q.contains('fhd')) return 4;
    if (q.contains('720') || q.contains('hd')) return 3;
    if (q.contains('480') || q.contains('sd')) return 2;
    if (q.contains('360') || q.contains('ld')) return 1;
    return 0;
  }

  String get displayName => channel.name;
  String get countryCode => channel.country;
  List<String> get categories => channel.categories;
}
