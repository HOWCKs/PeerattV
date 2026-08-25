class ChannelLogo {
  final String channel;
  final String? feed;
  final bool inUse;
  final List<String> tags;
  final int? width;
  final int? height;
  final String? format;
  final String url;

  ChannelLogo({
    required this.channel,
    this.feed,
    required this.inUse,
    required this.tags,
    this.width,
    this.height,
    this.format,
    required this.url,
  });

  factory ChannelLogo.fromJson(Map<String, dynamic> json) {
    return ChannelLogo(
      channel: json['channel'] as String? ?? '',
      feed: json['feed'] as String?,
      inUse: json['in_use'] as bool? ?? true,
      tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
      format: json['format'] as String?,
      url: json['url'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'channel': channel,
        'feed': feed,
        'in_use': inUse,
        'tags': tags,
        'width': width,
        'height': height,
        'format': format,
        'url': url,
      };
}
