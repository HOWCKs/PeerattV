/// Modelos do motor de Add-ons estilo Kodi.
///
/// O motor é genérico e aceita três formatos de repositório:
/// - Manifest JSON PeerattV ("addons.json", ver README);
/// - Arquivo M3U direto (vira add-on de lista única);
/// - **`addons.xml` nativo do Kodi** (repositórios como Vikings, com
///   `xbmc.addon.repository`, plugins, scripts etc. — ver KodiRepoService).
library;

enum AddonType { playlist, epg, repository, kodi }

AddonType addonTypeFromString(String? value) {
  switch (value) {
    case 'epg':
      return AddonType.epg;
    case 'repository':
      return AddonType.repository;
    case 'kodi':
      return AddonType.kodi;
    case 'playlist':
    default:
      return AddonType.playlist;
  }
}

String addonTypeToString(AddonType type) {
  switch (type) {
    case AddonType.epg:
      return 'epg';
    case AddonType.repository:
      return 'repository';
    case AddonType.kodi:
      return 'kodi';
    case AddonType.playlist:
      return 'playlist';
  }
}

/// Repositório de add-ons (equivalente a um "repo" Kodi / fonte).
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

/// Um add-on instalável.
///
/// Tipos:
/// - [AddonType.playlist]: fonte M3U que alimenta o Gerenciador de M3U;
/// - [AddonType.epg]: fonte de guia XMLTV;
/// - [AddonType.repository]: add-on `xbmc.addon.repository` do Kodi — ao
///   instalar, registra a fonte (`repoInfoUrl`) para navegar/instalar;
/// - [AddonType.kodi]: plugin/script/recurso Kodi (Python) — instalado como
///   entrada de catálogo (não é executável no PeerattV, que não embute o
///   interpretador do Kodi).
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

  // ---- Metadados específicos do formato Kodi (addons.xml) ------------------
  /// Conteúdo do plugin: video / audio / image / executable / multiple...
  final String? provides;
  /// Dependências (`<import addon="xbmc.python" version="3.0.0"/>`).
  final List<String> dependencies;
  /// URL do addons.xml de um add-on de repositório.
  final String? repoInfoUrl;
  /// Data dir de downloads zipados do repositório.
  final String? repoDataDir;
  /// Checksum (addons.xml.md5) do repositório.
  final String? repoChecksumUrl;
  /// Site do autor (`<source>` do metadata Kodi).
  final String? sourceUrl;
  /// Bases candidatas para localizar o zip do add-on (layout de mirror
  /// Kodi), em ordem de prioridade — meta-repositórios (ex.: Vikings)
  /// misturam zips próprios e de repositórios externos.
  final List<String> zipBases;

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
    this.provides,
    List<String>? dependencies,
    this.repoInfoUrl,
    this.repoDataDir,
    this.repoChecksumUrl,
    this.sourceUrl,
    List<String>? zipBases,
  })  : dependencies = dependencies ?? const [],
        zipBases = zipBases ?? const [];

  Addon copyWith({
    String? name,
    String? url,
    String? epgUrl,
    String? iconUrl,
    String? description,
    String? version,
    bool? enabled,
    DateTime? installedAt,
    String? repoInfoUrl,
    String? repoDataDir,
    String? repoChecksumUrl,
    String? sourceUrl,
    List<String>? zipBases,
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
      provides: provides,
      dependencies: dependencies,
      repoInfoUrl: repoInfoUrl ?? this.repoInfoUrl,
      repoDataDir: repoDataDir ?? this.repoDataDir,
      repoChecksumUrl: repoChecksumUrl ?? this.repoChecksumUrl,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      zipBases: zipBases ?? this.zipBases,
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
        'provides': provides,
        'dependencies': dependencies,
        'repo_info_url': repoInfoUrl,
        'repo_data_dir': repoDataDir,
        'repo_checksum_url': repoChecksumUrl,
        'source_url': sourceUrl,
        'zip_bases': zipBases,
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
      provides: json['provides'] as String?,
      dependencies:
          (json['dependencies'] as List?)?.map((e) => e.toString()).toList(),
      repoInfoUrl: json['repo_info_url'] as String?,
      repoDataDir: json['repo_data_dir'] as String?,
      repoChecksumUrl: json['repo_checksum_url'] as String?,
      sourceUrl: json['source_url'] as String?,
      zipBases:
          (json['zip_bases'] as List?)?.map((e) => e.toString()).toList(),
    );
  }

  /// Label amigável do tipo para exibição.
  String get typeLabel {
    switch (type) {
      case AddonType.epg:
        return 'EPG (XMLTV)';
      case AddonType.repository:
        return 'Repositório Kodi';
      case AddonType.kodi:
        return provides != null && provides!.trim().toLowerCase() == 'audio'
            ? 'Plugin Kodi (áudio)'
            : 'Plugin Kodi (Python)';
      case AddonType.playlist:
        return 'Playlist M3U';
    }
  }
}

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
