import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/channel.dart';
import '../models/enriched_channel.dart';
import '../models/logo.dart';
import '../models/stream.dart';
import '../services/iptv_api_service.dart';

class ChannelRepository {
  static const String _cacheChannelsKey = 'cached_channels_json';
  static const String _cacheStreamsKey = 'cached_streams_json';
  static const String _cacheLogosKey = 'cached_logos_json';
  static const String _cacheTimestampKey = 'cache_timestamp';

  final IptvApiService apiService;

  ChannelRepository({required this.apiService});

  Future<List<EnrichedChannel>> getEnrichedChannels({bool forceRefresh = false}) async {
    List<Channel>? channels;
    List<ChannelStream>? streams;
    List<ChannelLogo>? logos;

    try {
      if (!forceRefresh) {
        // Try to load from network first, fallback to cache on error
        final results = await Future.wait([
          apiService.fetchChannels(),
          apiService.fetchStreams(),
          apiService.fetchLogos(),
        ]);
        channels = results[0] as List<Channel>;
        streams = results[1] as List<ChannelStream>;
        logos = results[2] as List<ChannelLogo>;

        // Save to cache
        await _saveToCache(channels, streams, logos);
      } else {
        final results = await Future.wait([
          apiService.fetchChannels(),
          apiService.fetchStreams(),
          apiService.fetchLogos(),
        ]);
        channels = results[0] as List<Channel>;
        streams = results[1] as List<ChannelStream>;
        logos = results[2] as List<ChannelLogo>;
        await _saveToCache(channels, streams, logos);
      }
    } catch (e) {
      // On error, try cache
      final cached = await _loadFromCache();
      if (cached != null) {
        channels = cached.channels;
        streams = cached.streams;
        logos = cached.logos;
      } else {
        rethrow;
      }
    }

    return _mergeData(channels!, streams!, logos!);
  }

  Future<void> _saveToCache(
    List<Channel> channels,
    List<ChannelStream> streams,
    List<ChannelLogo> logos,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheChannelsKey, jsonEncode(channels.map((e) => e.toJson()).toList()));
      await prefs.setString(_cacheStreamsKey, jsonEncode(streams.map((e) => e.toJson()).toList()));
      await prefs.setString(_cacheLogosKey, jsonEncode(logos.map((e) => e.toJson()).toList()));
      await prefs.setString(_cacheTimestampKey, DateTime.now().toIso8601String());
    } catch (_) {
      // Ignore cache save errors
    }
  }

  Future<_CachedData?> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chStr = prefs.getString(_cacheChannelsKey);
      final stStr = prefs.getString(_cacheStreamsKey);
      final lgStr = prefs.getString(_cacheLogosKey);
      if (chStr == null || stStr == null || lgStr == null) return null;

      final chJson = jsonDecode(chStr) as List<dynamic>;
      final stJson = jsonDecode(stStr) as List<dynamic>;
      final lgJson = jsonDecode(lgStr) as List<dynamic>;

      final channels = chJson.map((e) => Channel.fromJson(e as Map<String, dynamic>)).toList();
      final streams = stJson.map((e) => ChannelStream.fromJson(e as Map<String, dynamic>)).toList();
      final logos = lgJson.map((e) => ChannelLogo.fromJson(e as Map<String, dynamic>)).toList();

      return _CachedData(channels: channels, streams: streams, logos: logos);
    } catch (_) {
      return null;
    }
  }

  List<EnrichedChannel> _mergeData(
    List<Channel> channels,
    List<ChannelStream> streams,
    List<ChannelLogo> logos,
  ) {
    // Group streams by channel id
    final Map<String, List<ChannelStream>> streamsByChannel = {};
    for (final s in streams) {
      final cid = s.channel;
      if (cid == null) continue;
      streamsByChannel.putIfAbsent(cid, () => []).add(s);
    }

    // Group logos by channel id, prefer in_use
    final Map<String, List<ChannelLogo>> logosByChannel = {};
    for (final l in logos) {
      logosByChannel.putIfAbsent(l.channel, () => []).add(l);
    }

    final List<EnrichedChannel> enriched = [];
    for (final ch in channels) {
      final chStreams = streamsByChannel[ch.id] ?? [];
      final chLogos = logosByChannel[ch.id] ?? [];

      String? logoUrl;
      if (chLogos.isNotEmpty) {
        // Prefer in_use and larger width
        chLogos.sort((a, b) {
          if (a.inUse != b.inUse) return a.inUse ? -1 : 1;
          final wa = a.width ?? 0;
          final wb = b.width ?? 0;
          return wb.compareTo(wa);
        });
        logoUrl = chLogos.first.url;
      }

      enriched.add(EnrichedChannel(
        channel: ch,
        streams: chStreams,
        logoUrl: logoUrl,
      ));
    }

    // Sort by name for better UX
    enriched.sort((a, b) => a.channel.name.compareTo(b.channel.name));
    return enriched;
  }

  Future<DateTime?> getLastCacheTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ts = prefs.getString(_cacheTimestampKey);
      if (ts == null) return null;
      return DateTime.tryParse(ts);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheChannelsKey);
    await prefs.remove(_cacheStreamsKey);
    await prefs.remove(_cacheLogosKey);
    await prefs.remove(_cacheTimestampKey);
  }
}

class _CachedData {
  final List<Channel> channels;
  final List<ChannelStream> streams;
  final List<ChannelLogo> logos;

  _CachedData({required this.channels, required this.streams, required this.logos});
}
