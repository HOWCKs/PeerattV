/// Parser de M3U em **isolate** — para listas gigantes (20k+ canais),
/// o parse na main thread trava a UI por segundos. Aqui, o parse roda
/// em isolate e devolve o resultado pronto.
library;

import 'package:flutter/foundation.dart';

import '../models/m3u_channel.dart';
import 'm3u_parser_service.dart';

class M3uIsolateParser {
  /// Parse completo em isolate. Retorna resultado com canais + EPG.
  static Future<M3uParseResult> parse(
    String content, {
    required String playlistId,
    required String playlistName,
  }) {
    return compute(
      _parseInIsolate,
      _ParseRequest(
        content: content,
        playlistId: playlistId,
        playlistName: playlistName,
      ),
    );
  }

  /// Parse de conteúdo potencialmente grande com progresso.
  static Future<M3uParseResult> parseWithProgress(
    String content, {
    required String playlistId,
    required String playlistName,
    void Function(int channels)? onProgress,
  }) async {
    final result = await parse(content,
        playlistId: playlistId, playlistName: playlistName);
    onProgress?.call(result.channels.length);
    return result;
  }
}

class _ParseRequest {
  final String content;
  final String playlistId;
  final String playlistName;

  const _ParseRequest({
    required this.content,
    required this.playlistId,
    required this.playlistName,
  });
}

M3uParseResult _parseInIsolate(_ParseRequest req) {
  return M3uParserService.parse(
    req.content,
    playlistId: req.playlistId,
    playlistName: req.playlistName,
  );
}
