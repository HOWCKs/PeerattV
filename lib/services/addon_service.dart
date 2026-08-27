/// Serviço do motor de Add-ons estilo Kodi: catálogo embutido, download de
/// repositórios e persistência local (repositórios + add-ons instalados).
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/addon.dart';
import 'm3u_service.dart';

class AddonService {
  static const String _reposKey = 'addon_repos_json';
  static const String _installedKey = 'addon_installed_json';
  static const String _settingsStoreKey = 'addon_settings_store';

  final M3uService m3uService;

  AddonService({M3uService? m3uService}) : m3uService = m3uService ?? M3uService();

  // ---------------------------------------------------------------------------
  // Catálogo embutido (Catálogo PeerattV)
  // ---------------------------------------------------------------------------

  /// Presets do catálogo. Entradas `community: true` (Vikings, KelTec...)
  /// pedem a URL do repositório/lista na instalação — endereços comunitários
  /// mudam com frequência e não são fixados pelo app.
  static const List<AddonCatalogEntry> catalog = [
    AddonCatalogEntry(
      id: 'org.iptv.br',
      name: 'IPTV Org — Brasil',
      description: 'Canais abertos do Brasil listados pelo projeto iptv-org.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/countries/br.m3u',
      emoji: '🇧🇷',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.pt',
      name: 'IPTV Org — Portugal',
      description: 'Canais abertos de Portugal listados pelo projeto iptv-org.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/countries/pt.m3u',
      emoji: '🇵🇹',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.news',
      name: 'IPTV Org — Notícias',
      description: 'Canais de notícias do mundo inteiro.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/categories/news.m3u',
      emoji: '📰',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.sports',
      name: 'IPTV Org — Esportes',
      description: 'Canais esportivos abertos e internacionais.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/categories/sports.m3u',
      emoji: '⚽',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.movies',
      name: 'IPTV Org — Filmes',
      description: 'Canais dedicados a cinema e filmes.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/categories/movies.m3u',
      emoji: '🎬',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.kids',
      name: 'IPTV Org — Infantil',
      description: 'Canais infantis e familiares.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/categories/kids.m3u',
      emoji: '🧸',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.music',
      name: 'IPTV Org — Música',
      description: 'Canais de música e clipes.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/categories/music.m3u',
      emoji: '🎵',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.documentary',
      name: 'IPTV Org — Documentários',
      description: 'Canais de documentários e ciência.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/categories/documentary.m3u',
      emoji: '🌍',
    ),
    AddonCatalogEntry(
      id: 'org.iptv.por',
      name: 'IPTV Org — Língua Portuguesa',
      description: 'Todos os canais em português do projeto iptv-org.',
      type: AddonType.playlist,
      presetUrl: 'https://iptv-org.github.io/iptv/languages/por.m3u',
      emoji: '🗣️',
    ),
    AddonCatalogEntry(
      id: 'community.vikings',
      name: 'Vikings',
      description:
          'Repositório oficial Vikings Build (formato Kodi addons.xml): '
          'add-ons BR/PT, repositórios e listas. Endereço da fonte: '
          'https://vikingskoditeam.github.io',
      type: AddonType.playlist,
      presetUrl:
          'https://raw.githubusercontent.com/vikingskoditeam/vikingskoditeam.github.io/master/matrix/addons.xml',
      emoji: '⚔️',
      community: true,
      urlHint: 'https://vikingskoditeam.github.io',
    ),
    AddonCatalogEntry(
      id: 'community.keltec',
      name: 'KelTec',
      description:
          'Pacote comunitário de listas e guias (estilo Kodi). Aceita fonte '
          'com addons.xml (Kodi), manifest JSON ou arquivo .m3u direto.',
      type: AddonType.playlist,
      emoji: '🛠️',
      community: true,
      urlHint: 'https://exemplo.com/addons.json',
    ),
    AddonCatalogEntry(
      id: 'community.custom',
      name: 'Repositório personalizado',
      description:
          'Adicione qualquer repositório no estilo Kodi: um manifest JSON '
          '(addons.json) ou um arquivo M3U direto.',
      type: AddonType.playlist,
      emoji: '🧩',
      community: true,
      urlHint: 'https://exemplo.com/addons.json',
    ),
  ];

  // ---------------------------------------------------------------------------
  // Persistência
  // ---------------------------------------------------------------------------

  Future<List<AddonRepo>> loadRepos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_reposKey);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => AddonRepo.fromJson(e as Map<String, dynamic>))
          .where((r) => r.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveRepos(List<AddonRepo> repos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _reposKey,
      jsonEncode(repos.map((r) => r.toJson()).toList()),
    );
  }

  Future<List<Addon>> loadInstalled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_installedKey);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Addon.fromJson(e as Map<String, dynamic>))
          .where((a) => a.id.isNotEmpty && a.url.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveInstalled(List<Addon> addons) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _installedKey,
      jsonEncode(addons.map((a) => a.toJson()).toList()),
    );
  }

  /// Valores preenchidos pelo usuário no settings.xml de um add-on.
  Future<Map<String, String>> loadAddonSettings(String addonId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsStoreKey);
      if (raw == null) return {};
      final store = jsonDecode(raw) as Map<String, dynamic>;
      final entry = store[addonId];
      if (entry is! Map<String, dynamic>) return {};
      return entry.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> saveAddonSettings(
      String addonId, Map<String, String> values) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final store = await _loadSettingsStore(prefs);
      store[addonId] = values;
      await prefs.setString(
          _settingsStoreKey, jsonEncode(store));
    } catch (_) {}
  }

  Future<Map<String, Map<String, String>>> _loadSettingsStore(
      SharedPreferences prefs) async {
    try {
      final raw = prefs.getString(_settingsStoreKey);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(
          k, (v as Map<String, dynamic>).map((a, b) => MapEntry(a, b.toString()))));
    } catch (_) {
      return {};
    }
  }

  // ---------------------------------------------------------------------------
  // Rede
  // ---------------------------------------------------------------------------

  /// Baixa um repositório (manifest JSON ou M3U) e devolve seus add-ons.
  Future<AddonManifestResult> fetchRepo(String url, {String? fallbackName}) {
    return m3uService.fetchRepo(url, fallbackName: fallbackName);
  }

  void dispose() => m3uService.dispose();
}
