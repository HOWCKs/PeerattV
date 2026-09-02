/// Provider do Gerenciador de M3U.
///
/// CRUD de listas (URL ou via add-ons), download/parse, cache local dos
/// canais por lista (SharedPreferences) e agregação para navegação/busca.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/addon.dart';
import '../models/m3u_channel.dart';
import '../models/m3u_playlist.dart';
import '../services/m3u_isolate_parser.dart';
import '../services/m3u_service.dart';
import '../services/xmltv_epg_service.dart';

class M3uPlaylistProvider extends ChangeNotifier {
  static const String _playlistsKey = 'm3u_playlists_json';
  static const String _channelsPrefix = 'm3u_channels_';
  /// Máximo de canais persistidos por lista (protege o SharedPreferences).
  static const int persistedChannelsCap = 5000;

  final M3uService _service;

  M3uPlaylistProvider({M3uService? service}) : _service = service ?? M3uService();

  List<M3uPlaylist> _playlists = [];
  final Map<String, List<M3uChannel>> _channelsByPlaylist = {};
  /// EPG XMLTV em memória por playlist (now/next por canal).
  final Map<String, XmltvEpgResult> _epgByPlaylist = {};
  final Set<String> _refreshing = {};
  bool _busy = false;
  bool _loaded = false;
  String? _lastError;
  String? _lastMessage;

  List<M3uPlaylist> get playlists {
    // Favoritas primeiro; dentro de cada grupo, mais recentes primeiro.
    final sorted = [..._playlists];
    sorted.sort((a, b) {
      if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
      final aa = a.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bb = b.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bb.compareTo(aa);
    });
    return List.unmodifiable(sorted);
  }
  bool get busy => _busy;
  bool get loaded => _loaded;
  String? get lastError => _lastError;
  String? get lastMessage => _lastMessage;

  bool isRefreshing(String playlistId) => _refreshing.contains(playlistId);

  List<M3uPlaylist> get enabledPlaylists =>
      _playlists.where((p) => p.enabled).toList();

  int get totalChannels => _channelsByPlaylist.values
      .fold(0, (sum, list) => sum + list.length);

  M3uPlaylist? playlistById(String id) {
    for (final p in _playlists) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<M3uChannel> channelsFor(String playlistId) =>
      _channelsByPlaylist[playlistId] ?? const [];

  /// EPG carregado (memória da sessão) para a playlist, se houver.
  XmltvEpgResult? epgFor(String playlistId) => _epgByPlaylist[playlistId];

  void setEpg(String playlistId, XmltvEpgResult epg) {
    _epgByPlaylist[playlistId] = epg;
    notifyListeners();
  }

  /// Canais de todas as listas habilitadas (ordenados por nome).
  List<M3uChannel> get combinedChannels {
    final result = <M3uChannel>[];
    for (final p in _playlists) {
      if (!p.enabled) continue;
      result.addAll(_channelsByPlaylist[p.id] ?? const []);
    }
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  /// Grupos existentes nas listas habilitadas, ordenados por nome.
  List<String> get availableGroups {
    final set = <String>{};
    for (final p in _playlists) {
      if (!p.enabled) continue;
      for (final c in _channelsByPlaylist[p.id] ?? const <M3uChannel>[]) {
        final g = c.group;
        if (g != null && g.isNotEmpty) set.add(g);
      }
    }
    final list = set.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  // ---------------------------------------------------------------------------
  // Persistência / carregamento
  // ---------------------------------------------------------------------------

  Future<void> loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_playlistsKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _playlists = decoded
              .whereType<Map<String, dynamic>>()
              .map(M3uPlaylist.fromJson)
              .where((p) => p.id.isNotEmpty && p.url.isNotEmpty)
              .toList();
        }
      }
    } catch (_) {
      _playlists = [];
    }
    _loaded = true;

    // Carrega canais do cache local (offline-first).
    for (final p in _playlists) {
      if (_channelsByPlaylist.containsKey(p.id)) continue;
      final cached = await _loadCachedChannels(p.id);
      if (cached.isNotEmpty) _channelsByPlaylist[p.id] = cached;
    }
    notifyListeners();
  }

  Future<List<M3uChannel>> _loadCachedChannels(String playlistId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_channelsPrefix$playlistId');
      if (raw == null) return const [];
      return M3uChannel.decodeList(raw);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _cacheChannels(String playlistId, List<M3uChannel> channels) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final capped = channels.length > persistedChannelsCap
          ? channels.sublist(0, persistedChannelsCap)
          : channels;
      await prefs.setString('$_channelsPrefix$playlistId', M3uChannel.encodeList(capped));
    } catch (_) {
      // Cache cheio / erro de escrita: segue sem cache.
    }
  }

  Future<void> _persistPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _playlistsKey,
        jsonEncode(_playlists.map((p) => p.toJson()).toList()),
      );
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // CRUD
  // ---------------------------------------------------------------------------

  /// Adiciona uma lista manual, baixa e faz parse imediatamente.
  Future<M3uPlaylist?> addPlaylist({
    required String name,
    required String url,
    String? epgUrl,
  }) async {
    if (url.trim().isEmpty) {
      _lastError = 'Informe a URL da lista.';
      notifyListeners();
      return null;
    }
    final id = 'p${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    var playlist = M3uPlaylist(
      id: id,
      name: name.trim().isEmpty ? 'Lista ${_playlists.length + 1}' : name.trim(),
      url: url.trim(),
      epgUrl: (epgUrl == null || epgUrl.trim().isEmpty) ? null : epgUrl.trim(),
      enabled: true,
      source: 'manual',
    );
    _playlists.add(playlist);
    await _persistPlaylists();
    notifyListeners();

    playlist = await refreshPlaylist(id) ?? playlist;
    return playlist;
  }

  /// Cria/atualiza a lista vinculada a um add-on (motor de add-ons).
  Future<void> upsertFromAddon(Addon addon) async {
    final id = 'addon:${addon.id}';
    final idx = _playlists.indexWhere((p) => p.id == id);
    if (addon.type != AddonType.playlist) return;

    if (idx >= 0) {
      _playlists[idx] = _playlists[idx].copyWith(
        name: addon.name,
        url: addon.url,
        epgUrl: addon.epgUrl ?? _playlists[idx].epgUrl,
        enabled: addon.enabled,
      );
    } else {
      _playlists.add(M3uPlaylist(
        id: id,
        name: addon.name,
        url: addon.url,
        epgUrl: addon.epgUrl,
        enabled: addon.enabled,
        source: 'addon:${addon.id}',
      ));
    }
    if (!addon.enabled) {
      _channelsByPlaylist.remove(id);
      await _removeCachedChannels(id);
    }
    await _persistPlaylists();
    notifyListeners();
  }

  /// Remove a lista vinculada a um add-on desinstalado.
  Future<void> removeAddonPlaylist(String addonId) async {
    final id = 'addon:$addonId';
    _playlists.removeWhere((p) => p.id == id);
    _channelsByPlaylist.remove(id);
    await _removeCachedChannels(id);
    await _persistPlaylists();
    notifyListeners();
  }

  Future<void> removePlaylist(String id) async {
    _playlists.removeWhere((p) => p.id == id);
    _channelsByPlaylist.remove(id);
    await _removeCachedChannels(id);
    await _persistPlaylists();
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    final idx = _playlists.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    _playlists[idx] =
        _playlists[idx].copyWith(favorite: !_playlists[idx].favorite);
    await _persistPlaylists();
    notifyListeners();
  }

  Future<void> setEnabled(String id, bool enabled) async {
    final idx = _playlists.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    _playlists[idx] = _playlists[idx].copyWith(enabled: enabled);
    await _persistPlaylists();
    notifyListeners();
  }

  Future<void> renamePlaylist(String id, String name) async {
    final idx = _playlists.indexWhere((p) => p.id == id);
    if (idx < 0 || name.trim().isEmpty) return;
    _playlists[idx] = _playlists[idx].copyWith(name: name.trim());
    await _persistPlaylists();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Atualização
  // ---------------------------------------------------------------------------

  /// Baixa/parseia a lista, atualiza contadores, cache e status.
  /// Retorna a lista atualizada ou null se não existir.
  Future<M3uPlaylist?> refreshPlaylist(String id) async {
    final idx = _playlists.indexWhere((p) => p.id == id);
    if (idx < 0) return null;
    final playlist = _playlists[idx];

    _refreshing.add(id);
    notifyListeners();
    try {
      final result = await _service.fetchPlaylist(
        playlist.url,
        playlistId: playlist.id,
        playlistName: playlist.name,
      );
      if (!result.ok || result.parsed == null) {
        _playlists[idx] = playlist.copyWith(
          lastError: result.error ?? 'Falha ao carregar a lista.',
        );
        _lastError = '${playlist.name}: ${result.error}';
        await _persistPlaylists();
        return _playlists[idx];
      }
      final parsed = result.parsed!;
      final epg = playlist.epgUrl ?? parsed.epgUrl;
      _channelsByPlaylist[id] = parsed.channels;
      _playlists[idx] = playlist.copyWith(
        channelCount: parsed.channels.length,
        lastUpdated: DateTime.now(),
        epgUrl: epg,
        clearError: true,
      );
      await _persistPlaylists();
      await _cacheChannels(id, parsed.channels);
      _lastMessage =
          '${playlist.name}: ${parsed.channels.length} canais carregados'
          '${parsed.ignoredEntries > 0 ? ' (${parsed.ignoredEntries} entradas ignoradas)' : ''}.';
      return _playlists[idx];
    } catch (e) {
      _playlists[idx] = playlist.copyWith(lastError: 'Erro: $e');
      return _playlists[idx];
    } finally {
      _refreshing.remove(id);
      notifyListeners();
    }
  }

  Future<void> refreshAll() async {
    _busy = true;
    notifyListeners();
    try {
      for (final p in List<M3uPlaylist>.from(_playlists)) {
        if (!p.enabled) continue;
        await refreshPlaylist(p.id);
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _removeCachedChannels(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_channelsPrefix$id');
    } catch (_) {}
  }

  void clearMessages() {
    _lastError = null;
    _lastMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}


