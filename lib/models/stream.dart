class ChannelStream {
  final String? channel;
  final String? feed;
  final String title;
  final String url;
  final String? referrer;
  final String? userAgent;
  final String? quality;
  final String? label;

  ChannelStream({
    this.channel,
    this.feed,
    required this.title,
    required this.url,
    this.referrer,
    this.userAgent,
    this.quality,
    this.label,
  });

  factory ChannelStream.fromJson(Map<String, dynamic> json) {
    return ChannelStream(
      channel: json['channel'] as String?,
      feed: json['feed'] as String?,
      title: json['title'] as String? ?? json['channel'] as String? ?? 'Stream',
      url: json['url'] as String? ?? '',
      referrer: json['referrer'] as String? ?? json['http_referrer'] as String?,
      userAgent: json['user_agent'] as String?,
      quality: json['quality'] as String?,
      label: json['label'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'channel': channel,
        'feed': feed,
        'title': title,
        'url': url,
        'referrer': referrer,
        'user_agent': userAgent,
        'quality': quality,
        'label': label,
      };

  bool get isHls => url.toLowerCase().contains('.m3u8');

  bool get isValidUrl {
    if (url.isEmpty) return false;
    final uri = Uri.tryParse(url);
    return uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
  }
}
