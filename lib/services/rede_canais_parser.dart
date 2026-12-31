import 'package:html/parser.dart' as html_parser;

import '../models/rede_canais_channel.dart';

class RedeCanaisParser {
  static List<RedeCanaisChannel> parseCatalog(String source, Uri baseUri) {
    final document = html_parser.parse(source);
    final channelsByUrl = <String, RedeCanaisChannel>{};

    for (final anchor in document.querySelectorAll('a[href]')) {
      final href = anchor.attributes['href'];
      if (href == null || href.trim().isEmpty) continue;

      final pageUri = _resolve(baseUri, href);
      if (pageUri == null || !_isRedeCanaisUri(pageUri)) continue;
      if (!pageUri.path.contains('/assistir-')) continue;

      final image = anchor.querySelector('img');
      final name = _cleanName(image?.attributes['alt'] ?? anchor.text);
      if (name.isEmpty) continue;

      final logoUri = image == null
          ? null
          : _resolve(
              baseUri,
              image.attributes['src'] ?? image.attributes['data-src'],
            );
      final channel = RedeCanaisChannel(
        id: pageUri.path,
        name: name,
        logoUrl: logoUri?.toString(),
        pageUrl: pageUri.toString(),
        number: _extractNumber(anchor.text),
      );
      final existing = channelsByUrl[channel.pageUrl];
      if (existing == null ||
          (existing.number == null && channel.number != null) ||
          (existing.logoUrl == null && channel.logoUrl != null)) {
        channelsByUrl[channel.pageUrl] = RedeCanaisChannel(
          id: channel.id,
          name: channel.name,
          logoUrl: channel.logoUrl ?? existing?.logoUrl,
          pageUrl: channel.pageUrl,
          number: channel.number ?? existing?.number,
        );
      }
    }

    final channels = channelsByUrl.values.toList();
    channels.sort((a, b) {
      final aNumber = int.tryParse(a.number ?? '');
      final bNumber = int.tryParse(b.number ?? '');
      if (aNumber != null && bNumber != null) {
        return aNumber.compareTo(bNumber);
      }
      if (aNumber != null) return -1;
      if (bNumber != null) return 1;
      return a.name.compareTo(b.name);
    });
    return channels;
  }

  static List<String> findStreamUrls(String source, Uri baseUri) {
    // Some players escape URLs as https:\/\/... inside JavaScript.
    final normalized = source
        .replaceAll('\\/', '/')
        .replaceAll('&amp;', '&')
        .replaceAll('\\u0026', '&');
    final urls = <String>{};
    final absoluteUrl = RegExp(
      r"""(?:https?:)?//[^\s"'<>]+""",
      caseSensitive: false,
    );

    for (final match in absoluteUrl.allMatches(normalized)) {
      final candidate = match.group(0)!;
      final m3u8Index = candidate.toLowerCase().indexOf('.m3u8');
      if (m3u8Index == -1) continue;

      var value = candidate.substring(0, m3u8Index + 6);
      final queryIndex = candidate.indexOf('?', m3u8Index + 6);
      if (queryIndex != -1) {
        value = candidate.substring(0, queryIndex) +
            candidate.substring(queryIndex).replaceAll(RegExp(r'[)\]};,]+$'), '');
      }
      value = value.replaceAll(RegExp(r'[)\]};,]+$'), '');
      if (value.startsWith('//')) value = 'https:$value';

      final uri = Uri.tryParse(value);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        urls.add(uri.toString());
      }
    }

    // Also support relative URLs inside quoted player configuration values.
    final quotedUrl = RegExp(r"""["']([^"']+?\.m3u8(?:\?[^"']*)?)["']""");
    for (final match in quotedUrl.allMatches(normalized)) {
      final value = match.group(1);
      if (value == null || value.contains('://')) continue;
      final uri = _resolve(baseUri, value);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        urls.add(uri.toString());
      }
    }

    return urls.toList();
  }

  static bool _isRedeCanaisUri(Uri uri) {
    final host = uri.host.toLowerCase();
    return host == 'redecanais.am' || host.endsWith('.redecanais.am');
  }

  static Uri? _resolve(Uri baseUri, String? value) {
    if (value == null || value.trim().isEmpty) return null;
    try {
      return baseUri.resolve(value.trim());
    } on FormatException {
      return null;
    }
  }

  static String _cleanName(String value) {
    var text = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    text = text.replaceFirst(RegExp(r'^\d{1,3}\s*'), '');
    text = text.replaceFirst(RegExp(r'^Assistindo\s*', caseSensitive: false), '');
    return text.trim();
  }

  static String? _extractNumber(String value) {
    final match = RegExp(r'\b(\d{1,3})\b').firstMatch(value);
    return match?.group(1);
  }
}
