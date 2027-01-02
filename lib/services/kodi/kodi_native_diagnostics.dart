import 'dart:async';

import 'package:flutter/services.dart';

import 'kodi_diagnostics.dart';

/// Reads the persistent Android event store without consuming its files.
///
/// The channel is optional on non-Android builds. A missing plugin disables
/// polling rather than being reported as a Kodi playback failure.
class KodiNativeDiagnostics {
  KodiNativeDiagnostics(this.store, {MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.howcks.peerattv/kodi');

  final KodiDiagnosticStore store;
  final MethodChannel _channel;
  Timer? _timer;
  bool _enabled = true;
  bool _disposed = false;
  int _generation = 0;

  void start() {
    if (_disposed || !_enabled || _timer != null) return;
    unawaited(refresh());
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(refresh());
    });
  }

  Future<void> refresh() async {
    if (_disposed || !_enabled) return;
    final generation = _generation;
    try {
      final events = await _channel.invokeMethod<List<dynamic>>('getDiagnostics');
      if (_disposed || generation != _generation) return;
      if (events != null) store.mergeNativeEvents(events);
      store.refresh();
    } on MissingPluginException {
      if (_disposed || generation != _generation) return;
      _enabled = false;
      _timer?.cancel();
      _timer = null;
    } on PlatformException catch (error) {
      if (_disposed || generation != _generation) return;
      store.recordError(
        error,
        operation: 'readNativeDiagnostics',
        details: error.details,
      );
    } catch (error) {
      if (_disposed || generation != _generation) return;
      store.recordError(error, operation: 'readNativeDiagnostics');
    }
  }

  Future<void> clear() async {
    if (_disposed) return;
    _generation++;
    try {
      await _channel.invokeMethod<bool>('clearDiagnostics');
    } on MissingPluginException {
      // The in-memory store is still cleared by the screen.
    }
    if (!_disposed) store.clear();
  }

  void dispose() {
    _disposed = true;
    _generation++;
    _enabled = false;
    _timer?.cancel();
    _timer = null;
  }
}
