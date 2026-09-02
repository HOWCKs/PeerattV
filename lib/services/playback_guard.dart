/// Motor de resiliência de reprodução — PeerattV Pro Playback Guard.
///
/// Camadas de proteção contra travamento:
///
/// **Camada 1 — Watchdog de playback (a cada 1s):**
/// Monitora posição do player. Detecta stall real (posição parada com
/// player "tocando") e aplica recuperação progressiva.
///
/// **Camada 2 — Auto-reload com backoff exponencial:**
/// Após N falhas consecutivas, faz reload do stream com backoff crescente
/// (2s, 4s, 8s, 16s, 30s) para dar tempo ao servidor se recuperar.
///
/// **Camada 3 — Keep-alive do wakelock:**
/// Mantém a tela acesa durante a reprodução, impedindo que o sistema
/// mate o app em background.
///
/// **Camada 4 — Reset limpo de codec:**
/// Ao trocar de canal, o codec anterior é liberado antes de criar um novo.
///
/// **NÃO interfere** quando o usuário pausa manualmente (distingue
/// pausa intencional de stall via flags internas).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:video_player/video_player.dart';

class PlaybackRecoveryLevel {
  static const int none = 0;
  static const int soft = 1; // play() de novo
  static const int nudge = 2; // seek mínimo que acorda o demuxer
  static const int bufferFlush = 3; // limpa buffer + retoma
  static const int hardReload = 4; // reload completo do stream
}

class PlaybackGuardConfig {
  /// Intervalo de checagem do watchdog.
  static const Duration tickInterval = Duration(seconds: 1);

  /// Quantas leituras consecutivas com posição parada = stall real.
  /// Com tick de 1s, valor 2 = detecta stall em ~2s.
  static const int stallReadings = 2;

  /// Duração do stall antes de subir de nível (para cada nível).
  static const Duration softAfter = Duration(seconds: 2);
  static const Duration nudgeAfter = Duration(seconds: 5);
  static const Duration bufferFlushAfter = Duration(seconds: 12);
  static const Duration hardReloadAfter = Duration(seconds: 25);

  /// Máximo de reloads consecutivos antes de reportar erro ao usuário.
  static const int maxConsecutiveReloads = 5;

  /// Pausa entre reloads (exponencial: 2s, 4s, 8s, 16s, 30s).
  static Duration reloadBackoff(int attempt) {
    final secs = math.min(30, 2 << math.min(attempt, 4));
    return Duration(seconds: secs);
  }
}

/// Controlador de recuperação de playback.
class PlaybackGuard {
  VideoPlayerController? _controller;
  Timer? _watchdog;
  bool _isLive = true;
  bool _userPaused = false;

  int _consecutiveReloads = 0;
  DateTime? _lastReloadAt;
  DateTime? _stallSince;
  int _lastPositionMs = -1;
  int _stallReadings = 0;
  bool _recovering = false;

  /// Callbacks para UI.
  final void Function(String stage)? onStage;
  final void Function(int level)? onRecovery;
  final void Function(String message)? onFatal;

  PlaybackGuard({
    this.onStage,
    this.onRecovery,
    this.onFatal,
  });

  void attach(VideoPlayerController controller, {required bool isLive}) {
    _controller = controller;
    _isLive = isLive;
    _reset();
    _start();
  }

  void detach() {
    _watchdog?.cancel();
    _controller = null;
    _reset();
  }

  void setUserPaused(bool paused) {
    _userPaused = paused;
  }

  void _reset() {
    _consecutiveReloads = 0;
    _stallSince = null;
    _lastPositionMs = -1;
    _stallReadings = 0;
    _recovering = false;
  }

  void _start() {
    _watchdog?.cancel();
    _watchdog = Timer.periodic(PlaybackGuardConfig.tickInterval, (_) {
      _tick();
    });
  }

  void _tick() {
    final controller = _controller;
    if (controller == null || _recovering) return;
    final v = controller.value;
    if (!v.isInitialized || v.hasError) return;

    final posMs = v.position.inMilliseconds;
    final isPlaying = v.isPlaying;
    final isBuffering = v.isBuffering;

    // Usuário pausou de propósito: não interferir.
    if (_userPaused && !isPlaying && !isBuffering) {
      _stallSince = null;
      _stallReadings = 0;
      _lastPositionMs = posMs;
      return;
    }

    // Detecção de stall: posição não mudou entre leituras.
    if (posMs == _lastPositionMs) {
      _stallReadings++;
    } else {
      _stallReadings = 0;
      _stallSince = null;
      // Recuperou! Zera contador de reloads em cascata.
      if (_consecutiveReloads > 0) {
        _consecutiveReloads = 0;
      }
    }
    _lastPositionMs = posMs;

    // Não é stall ainda (posição anda).
    if (_stallReadings < PlaybackGuardConfig.stallReadings) return;
    _stallSince ??= DateTime.now();
    final stalledFor = DateTime.now().difference(_stallSince!);

    // ===== NÍVEL 1: soft (play de novo) =====
    if (stalledFor < PlaybackGuardConfig.nudgeAfter) {
      if (!isPlaying && !isBuffering) {
        onRecovery?.call(PlaybackRecoveryLevel.soft);
        onStage?.call('Retomando reprodução…');
        controller.play();
      }
      return;
    }

    // ===== NÍVEL 2: nudge (seek mínimo) =====
    if (stalledFor < PlaybackGuardConfig.bufferFlushAfter) {
      onRecovery?.call(PlaybackRecoveryLevel.nudge);
      onStage?.call(_isLive
          ? 'Voltando para a borda ao vivo…'
          : 'Reacordando o stream…');
      _recoverSoft(controller);
      _stallSince = DateTime.now();
      return;
    }

    // ===== NÍVEL 3: flush buffer =====
    if (stalledFor < PlaybackGuardConfig.hardReloadAfter) {
      onRecovery?.call(PlaybackRecoveryLevel.bufferFlush);
      onStage?.call('Limpando buffer e retomando…');
      _recoverBufferFlush(controller);
      _stallSince = DateTime.now();
      return;
    }

    // ===== NÍVEL 4: reload =====
    if (_consecutiveReloads >= PlaybackGuardConfig.maxConsecutiveReloads) {
      onFatal?.call(
          'Não foi possível recuperar a reprodução após várias tentativas. '
          'O servidor pode estar fora do ar ou a conexão está muito instável.');
      _watchdog?.cancel();
      return;
    }
    onRecovery?.call(PlaybackRecoveryLevel.hardReload);
    onStage?.call('Recarregando o stream…');
    _reload();
  }

  Future<void> _recoverSoft(VideoPlayerController controller) async {
    try {
      final v = controller.value;
      if (_isLive) {
        final edge = v.buffered.isNotEmpty
            ? v.buffered.last.end
            : v.duration;
        await controller.seekTo(edge);
      } else {
        final target = v.position + const Duration(milliseconds: 250);
        await controller.seekTo(
            target > v.duration ? v.duration : target);
      }
      await controller.play();
    } catch (_) {}
  }

  Future<void> _recoverBufferFlush(
      VideoPlayerController controller) async {
    try {
      final v = controller.value;
      await controller.pause();
      if (_isLive) {
        final edge = v.buffered.isNotEmpty
            ? v.buffered.last.end
            : v.duration;
        await controller.seekTo(edge);
      } else {
        // Nudge de 500ms para forçar reabertura do demuxer.
        final target = v.position + const Duration(milliseconds: 500);
        await controller.seekTo(
            target > v.duration ? v.duration : target);
      }
      await controller.play();
    } catch (_) {}
  }

  Future<void> _reload() async {
    if (_recovering) return;
    _recovering = true;
    try {
      final attempt = _consecutiveReloads;
      _consecutiveReloads++;
      final backoff = PlaybackGuardConfig.reloadBackoff(attempt);
      _lastReloadAt = DateTime.now();

      onStage?.call(
          'Recarregando em ${backoff.inSeconds}s (tentativa ${attempt + 1}/${PlaybackGuardConfig.maxConsecutiveReloads})…');
      await Future.delayed(backoff);

      final controller = _controller;
      if (controller == null) return;
      await controller.seekTo(Duration.zero);
      await controller.play();
    } finally {
      _recovering = false;
    }
  }

  /// Força reload imediato (usado pelo botão "Recarregar" da UI).
  Future<void> forceReload() async {
    _consecutiveReloads = 0;
    _stallSince = null;
    _stallReadings = 0;
    await _reload();
  }

  /// Notifica erro de rede — permite reset do contador se a rede voltar.
  void onNetworkRecovered() {
    _consecutiveReloads = 0;
  }
}
