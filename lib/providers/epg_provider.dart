import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/epg_program.dart';
import '../services/epg_service.dart';

class EpgProvider extends ChangeNotifier {
  final EpgService _service;
  final Map<String, List<EpgProgram>> _schedules = {};
  final Set<String> _loadingChannels = {};
  Timer? _tickerTimer;

  EpgProvider({EpgService? service}) : _service = service ?? EpgService() {
    // Tick every 30 seconds to refresh live program progress smoothly
    _tickerTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_schedules.isNotEmpty) {
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _tickerTimer?.cancel();
    super.dispose();
  }

  bool isChannelLoading(String channelId) => _loadingChannels.contains(channelId);

  List<EpgProgram> getSchedule(String channelId) {
    return _schedules[channelId] ?? [];
  }

  /// Returns the program currently playing live on this channel
  EpgProgram? getLiveProgram(String channelId) {
    final schedule = _schedules[channelId];
    if (schedule == null || schedule.isEmpty) return null;
    final now = DateTime.now();
    for (final p in schedule) {
      if (now.isAfter(p.start) && now.isBefore(p.end)) {
        return p;
      }
    }
    // Fallback: if within today, return the closest current or next
    return schedule.firstWhere((p) => p.end.isAfter(now), orElse: () => schedule.last);
  }

  /// Returns the next program scheduled after the live one
  EpgProgram? getNextProgram(String channelId) {
    final schedule = _schedules[channelId];
    if (schedule == null || schedule.isEmpty) return null;
    final now = DateTime.now();
    final upcoming = schedule.where((p) => p.start.isAfter(now)).toList();
    return upcoming.isNotEmpty ? upcoming.first : null;
  }

  /// Returns all upcoming programs from now onwards
  List<EpgProgram> getUpcomingPrograms(String channelId) {
    final schedule = _schedules[channelId];
    if (schedule == null) return [];
    final now = DateTime.now();
    return schedule.where((p) => p.end.isAfter(now)).toList();
  }

  /// Loads EPG schedule for a channel
  Future<List<EpgProgram>> loadEpgForChannel(
    String channelId, {
    String? channelName,
    List<String>? categories,
  }) async {
    if (_schedules.containsKey(channelId) && _schedules[channelId]!.isNotEmpty) {
      return _schedules[channelId]!;
    }

    _loadingChannels.add(channelId);
    notifyListeners();

    try {
      final schedule = await _service.getEpgForChannel(
        channelId,
        channelName: channelName,
        categories: categories,
      );
      _schedules[channelId] = schedule;
      return schedule;
    } catch (_) {
      return [];
    } finally {
      _loadingChannels.remove(channelId);
      notifyListeners();
    }
  }

  /// Preload EPG for a batch of channels in background
  void preloadBatch(List<String> channelIds, {Map<String, String>? names, Map<String, List<String>>? categories}) {
    for (final id in channelIds) {
      if (!_schedules.containsKey(id)) {
        loadEpgForChannel(
          id,
          channelName: names?[id],
          categories: categories?[id],
        );
      }
    }
  }
}
