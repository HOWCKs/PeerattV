/// Traduz erros crus do player (video_player/ExoPlayer) para mensagens
/// acionáveis em português.
library;

String friendlyPlayerError(String rawDescription) {
  final s = rawDescription.toLowerCase();

  if (s.contains('cleartext') || (s.contains('not permitted') && s.contains('http'))) {
    return 'Tráfego HTTP puro bloqueado pelo Android. '
        'Atualize o aplicativo (v1.3.1+) que libera HTTP para streams IPTV.';
  }
  if (s.contains('source error')) {
    return 'O servidor recusou ou não entregou o stream: canal offline, '
        'User-Agent bloqueado, link expirado ou formato não suportado '
        '(ex.: MPEG-TS protegido).';
  }
  if (s.contains('403') || s.contains('forbidden') || s.contains('accessdenied')) {
    return 'Servidor recusou o acesso (403): link expirou ou exige '
        'User-Agent/Referer específico da lista.';
  }
  if (s.contains('404') || s.contains('not found')) {
    return 'Stream não encontrado (404): o link está morto.';
  }
  if (s.contains('timeout') ||
      s.contains('unable to connect') ||
      s.contains('failed to connect') ||
      s.contains('network')) {
    return 'Não foi possível conectar ao servidor (offline, lento ou fora do ar).';
  }
  if (s.contains('drm') || s.contains('widevine') || s.contains('clearkey')) {
    return 'Stream protegido por DRM — não suportado neste player.';
  }
  if (s.contains('codec') || s.contains('decoder') || s.contains('h265') || s.contains('hevc')) {
    return 'Formato de vídeo/áudio não suportado pelo aparelho '
        '(ex.: H.265/HEVC sem decodificador de hardware).';
  }
  if (s.contains('block') || s.contains('unsupported')) {
    return 'Stream bloqueado ou não suportado por este aparelho.';
  }
  return 'Falha na reprodução: o stream pode estar offline ou incompatível.';
}

/// Versão curta do erro técnico para exibir como detalhe.
String compactTechnicalDetail(String rawDescription, {int maxChars = 160}) {
  final t = rawDescription.trim().replaceAll('\n', ' ');
  if (t.length <= maxChars) return t;
  return '${t.substring(0, maxChars)}…';
}
