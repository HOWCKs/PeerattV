class EpgGuide {
  final String channel;
  final String site;
  final String? siteId;
  final String? lang;
  final String? url;
  final int? days;

  EpgGuide({
    required this.channel,
    required this.site,
    this.siteId,
    this.lang,
    this.url,
    this.days,
  });

  factory EpgGuide.fromJson(Map<String, dynamic> json) {
    return EpgGuide(
      channel: json['channel'] as String? ?? '',
      site: json['site'] as String? ?? '',
      siteId: json['site_id'] as String?,
      lang: json['lang'] as String?,
      url: json['url'] as String?,
      days: (json['days'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'channel': channel,
        'site': site,
        'site_id': siteId,
        'lang': lang,
        'url': url,
        'days': days,
      };
}
