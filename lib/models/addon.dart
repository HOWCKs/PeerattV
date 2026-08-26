/// Modelos do motor de Add-ons estilo Kodi.
///
/// O motor é genérico: um "repositório" é qualquer URL que retorne um
/// manifest JSON (formato PeerattV, ver README) ou diretamente um arquivo
/// M3U. Add-ons do tipo `playlist` alimentam o Gerenciador de M3U e os
/// add-ons do tipo `epg` guardam fontes de guia de programação (XMLTV).
library;

enum AddonType { playlist, epg }

AddonType addonTypeFromString(String? value) {
  switch (value) {
    case 'epg':
      return AddonType.epg;
    case 'playlist':
    default:
      return AddonType.playlist;
  }
}

String addonTypeToString(AddonType type) =>
    type == AddonType.epg ? 'epg' : 'playlist';

/// Repositório de add-ons (equivalente a um "repo" Kodi).
class AddonRepo {
  final String id;
  final String name;
  final String url;
  final String? author;
  final String? version;
  final String? description;
  final bool builtin; // vem do catálogo embutido (não pode ser removido)
  final DateTime? addedAt;
  final DateTime? lastRefresh;

  AddonRepo({
    required this.id,
    required this.name,
    required this.url,
    this.author,
    this.version,
    this.description,
    this.builtin = false,
    this.addedAt,
    this.lastRefresh,
  });

  AddonRepo copyWith({
    String? name,
    String? url,
    String? author,
    String? version,
    String? description,
    DateTime? lastRefresh,
  }) {
    return AddonRepo(
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      author: author ?? this.author,
      version: version ?? this.version,
      description: description ?? this.description,
      builtin: builtin,
      addedAt: addedAt,
      lastRefresh: lastRefresh ?? this.lastRefresh,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'author': author,
        'version': version,
        'description': description,
        'builtin': builtin,
        'added_at': addedAt?.toIso8601String(),
        'last_refresh': lastRefresh?.toIso8601String(),
      };

  factory AddonRepo.fromJson(Map<String, dynamic> json) {
    return AddonRepo(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Repositório',
      url: json['url'] as String? ?? '',
      author: json['author'] as String?,
      version: json['version'] as String?,
      description: json['description'] as String?,
      builtin: json['builtin'] as bool? ?? false,
      addedAt: DateTime.tryParse(json['added_at'] as String? ?? ''),
      lastRefresh: DateTime.tryParse(json['last_refresh'] as String? ?? ''),
    );
  }
}

/// Um add-on instalável (fonte de playlist M3U ou de EPG).
class Addon {
  final String id;
  final String name;
  final AddonType type;
  final String url;
  final String? epgUrl;
  final String? iconUrl;
  final String? description;
  final String? author;
  final String? version;
  final String repoId;
  final String repoName;
  final bool enabled;
  final DateTime? installedAt;

  Addon({
    required this.id,
    required this.name,
    required this.type,
    required this.url,
    this.epgUrl,
    this.iconUrl,
    this.description,
    this.author,
    this.version,
    required this.repoId,
    required this.repoName,
    this.enabled = true,
    this.installedAt,
  });

  Addon copyWith({
    String? name,
    String? url,
    String? epgUrl,
    String? iconUrl,
    String? description,
    String? version,
    bool? enabled,
    DateTime? installedAt,
  }) {
    return Addon(
      id: id,
      name: name ?? this.name,
      type: type,
      url: url ?? this.url,
      epgUrl: epgUrl ?? this.epgUrl,
      iconUrl: iconUrl ?? this.iconUrl,
      description: description ?? this.description,
      author: author ?? this.author,
      version: version ?? this.version,
      repoId: repoId,
      repoName: repoName,
      enabled: enabled ?? this.enabled,
      installedAt: installedAt ?? this.installedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': addonTypeToString(type),
        'url': url,
        'epg_url': epgUrl,
        'icon_url': iconUrl,
        'description': description,
        'author': author,
        'version': version,
        'repo_id': repoId,
        'repo_name': repoName,
        'enabled': enabled,
        'installed_at': installedAt?.toIso8601String(),
      };

  factory Addon.fromJson(Map<String, dynamic> json) {
    return Addon(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Add-on',
      type: addonTypeFromString(json['type'] as String?),
      url: json['url'] as String? ?? '',
      epgUrl: json['epg_url'] as String?,
      iconUrl: json['icon_url'] as String?,
      description: json['description'] as String?,
      author: json['author'] as String?,
      version: json['version'] as String?,
      repoId: json['repo_id'] as String? ?? 'peerattv.catalog',
      repoName: json['repo_name'] as String? ?? 'Catálogo PeerattV',
      enabled: json['enabled'] as bool? ?? true,
      installedAt: DateTime.tryParse(json['installed_at'] as String? ?? ''),
    );
  }

  /// Label amigável do tipo para exibição.
  String get typeLabel => type == AddonType.epg ? 'EPG (XMLTV)' : 'Playlist M3U';
}

/// Entrada do catálogo embutido (presets como Vikings, KelTec e listas
/// iptv-org). Quando [presetUrl] é nula, a instalação pede a URL ao usuário —
/// padrão em add-ons comunitários cujos endereços mudam com frequência.
class AddonCatalogEntry {
  final String id;
  final String name;
  final String description;
  final AddonType type;
  final String? presetUrl;
  final String? presetEpgUrl;
  final String? iconUrl;
  final String emoji;
  final bool community;
  final String urlHint;

  const AddonCatalogEntry({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    this.presetUrl,
    this.presetEpgUrl,
    this.iconUrl,
    required this.emoji,
    this.community = false,
    this.urlHint = 'https://exemplo.com/lista.m3u',
  });

  Addon toAddon() {
    return Addon(
      id: id,
      name: name,
      type: type,
      url: presetUrl ?? '',
      epgUrl: presetEpgUrl,
      iconUrl: iconUrl,
      description: description,
      author: community ? 'Comunidade' : 'iptv-org',
      version: '1.0.0',
      repoId: community ? 'community' : 'peerattv.catalog',
      repoName: community ? 'Repositórios da comunidade' : 'Catálogo PeerattV',
      enabled: true,
      installedAt: DateTime.now(),
    );
  }
}
