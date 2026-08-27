/// Modelo de uma lista M3U gerenciada pelo app.
library;

class M3uPlaylist {
  final String id;
  final String name;
  final String url;
  final String? epgUrl;
  final bool enabled;
  /// 'manual' ou 'addon:<addonId>' quando criada pelo motor de add-ons.
  final String source;
  final int channelCount;
  final DateTime? lastUpdated;
  final String? lastError;
  /// Quando a lista foi adicionada ao app (exibida no gerenciador).
  final DateTime? addedAt;
  /// Lista favorita — aparece no topo com ⭐.
  final bool favorite;

  M3uPlaylist({
    required this.id,
    required this.name,
    required this.url,
    this.epgUrl,
    this.enabled = true,
    this.source = 'manual',
    this.channelCount = 0,
    this.lastUpdated,
    this.lastError,
    DateTime? addedAt,
    this.favorite = false,
  }) : addedAt = addedAt ?? DateTime.now();

  bool get isFromAddon => source.startsWith('addon:');

  String? get addonId => isFromAddon ? source.substring('addon:'.length) : null;

  M3uPlaylist copyWith({
    String? name,
    String? url,
    String? epgUrl,
    bool? enabled,
    int? channelCount,
    DateTime? lastUpdated,
    String? lastError,
    bool clearError = false,
    bool? favorite,
  }) {
    return M3uPlaylist(
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      epgUrl: epgUrl ?? this.epgUrl,
      enabled: enabled ?? this.enabled,
      source: source,
      channelCount: channelCount ?? this.channelCount,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      lastError: clearError ? null : (lastError ?? this.lastError),
      addedAt: addedAt,
      favorite: favorite ?? this.favorite,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'epg_url': epgUrl,
        'enabled': enabled,
        'source': source,
        'channel_count': channelCount,
        'last_updated': lastUpdated?.toIso8601String(),
        'last_error': lastError,
        'added_at': addedAt?.toIso8601String(),
        'favorite': favorite,
      };

  factory M3uPlaylist.fromJson(Map<String, dynamic> json) {
    return M3uPlaylist(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Lista',
      url: json['url'] as String? ?? '',
      epgUrl: json['epg_url'] as String?,
      enabled: json['enabled'] as bool? ?? true,
      source: json['source'] as String? ?? 'manual',
      channelCount: json['channel_count'] as int? ?? 0,
      lastUpdated: DateTime.tryParse(json['last_updated'] as String? ?? ''),
      lastError: json['last_error'] as String?,
      addedAt: DateTime.tryParse(json['added_at'] as String? ?? '') ?? DateTime.now(),
      favorite: json['favorite'] as bool? ?? false,
    );
  }
}
