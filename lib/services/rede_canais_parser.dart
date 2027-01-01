import 'package:html/dom.dart' as dom;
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
        category: _extractCategory(anchor),
        description: _extractDescription(anchor),
        etv: _extractEtv(anchor),
        iframeUrl: _extractIframe(anchor, baseUri)?.toString(),
        authorizedHlsUrl: _extractAuthorizedHls(anchor, baseUri)?.toString(),
      );
      final existing = channelsByUrl[channel.pageUrl];
      if (existing == null ||
          (existing.number == null && channel.number != null) ||
          (existing.logoUrl == null && channel.logoUrl != null) ||
          (existing.category == null && channel.category != null) ||
          (existing.description == null && channel.description != null) ||
          (existing.etv == null && channel.etv != null) ||
          (existing.iframeUrl == null && channel.iframeUrl != null) ||
          (existing.authorizedHlsUrl == null &&
              channel.authorizedHlsUrl != null)) {
        channelsByUrl[channel.pageUrl] = RedeCanaisChannel(
          id: channel.id,
          name: channel.name,
          logoUrl: channel.logoUrl ?? existing?.logoUrl,
          pageUrl: channel.pageUrl,
          number: channel.number ?? existing?.number,
          category: channel.category ?? existing?.category,
          description: channel.description ?? existing?.description,
          etv: channel.etv ?? existing?.etv,
          iframeUrl: channel.iframeUrl ?? existing?.iframeUrl,
          authorizedHlsUrl:
              channel.authorizedHlsUrl ?? existing?.authorizedHlsUrl,
          verified: channel.verified ?? existing?.verified,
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

  /// Diagnostic/metadata extraction helper. Playback must use only
  /// [RedeCanaisChannel.authorizedHlsUrl], never these discovered URLs.
  static List<String> findStreamUrls(String source, Uri baseUri) {
    // Some players escape URLs as https:\/\/... inside JavaScript.
    final normalized = source
        .replaceAll('\\/', '/')
        .replaceAll('&amp;', '&')
        .replaceAll('\\u0026', '&');
    final urls = <String>{};
    final absoluteUrl = RegExp(
      r"""(?:https?:)?//[^\s"'<>]+?\.m3u8(?:\?[^\s"'<>]*)?""",
      caseSensitive: false,
    );

    for (final match in absoluteUrl.allMatches(normalized)) {
      var value = match.group(0)!;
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

  static String? _extractDescription(dom.Element anchor) {
    const attributes = [
      'data-description',
      'data-seo-description',
      'description',
    ];
    for (final key in attributes) {
      final value = anchor.attributes[key];
      if (value != null && value.trim().isNotEmpty) return value.trim();
    }

    final descriptionElement = anchor.querySelector(
      '[data-description], [data-seo-description], .description, .channel-description',
    );
    if (descriptionElement != null) {
      for (final key in attributes) {
        final value = descriptionElement.attributes[key];
        if (value != null && value.trim().isNotEmpty) return value.trim();
      }
      final text = descriptionElement.text.trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  static String? _extractEtv(dom.Element anchor) {
    for (final key in ['data-etv', 'data-channel-key']) {
      final value = anchor.attributes[key];
      if (value != null && value.trim().isNotEmpty) return value.trim();
    }

    final href = anchor.attributes['href'];
    if (href == null) return null;
    final match = RegExp(r'[?&]etv=([^&#]+)').firstMatch(href);
    if (match == null) return null;
    return Uri.decodeComponent(match.group(1)!);
  }

  static Uri? _extractIframe(dom.Element anchor, Uri baseUri) {
    final iframe = anchor.querySelector('iframe[src]');
    final value = iframe?.attributes['src'] ??
        anchor.attributes['data-player-url'] ??
        anchor.attributes['data-iframe'];
    return _resolve(baseUri, value);
  }

  /// Reads a stream only when the source explicitly marks it as authorized.
  /// Ordinary HLS URLs in scripts or player configuration are not authorization.
  static Uri? _extractAuthorizedHls(dom.Element anchor, Uri baseUri) {
    final value = anchor.attributes['data-authorized-hls'];
    if (value == null || value.trim().isEmpty) return null;
    final uri = _resolve(baseUri, value);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        !uri.path.toLowerCase().endsWith('.m3u8')) {
      return null;
    }
    return uri;
  }

  static String? _extractCategory(dom.Element anchor) {
    const attributes = [
      'data-category',
      'data-channel-type',
      'data-type',
      'data-category-name',
    ];
    for (final key in attributes) {
      final value = anchor.attributes[key];
      if (value != null && value.trim().isNotEmpty) return value.trim();
    }

    final categoryElement = anchor.querySelector(
      '[data-category], [data-channel-type], .category, .channel-category',
    );
    if (categoryElement != null) {
      for (final key in attributes) {
        final value = categoryElement.attributes[key];
        if (value != null && value.trim().isNotEmpty) return value.trim();
      }
      final text = categoryElement.text.trim();
      if (text.isNotEmpty) return text;
    }

    // Some catalogs put the category on a wrapping section or card.
    dom.Node? parent = anchor.parent;
    for (var depth = 0; parent != null && depth < 3; depth++) {
      final current = parent;
      if (current is! dom.Element) break;
      for (final key in attributes) {
        final value = current.attributes[key];
        if (value != null && value.trim().isNotEmpty) return value.trim();
      }
      parent = current.parent;
    }
    return null;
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
