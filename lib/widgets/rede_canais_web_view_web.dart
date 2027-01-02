import 'dart:async';
import 'dart:html' as html;
import 'dart:ui_web' as ui;

import 'package:flutter/widgets.dart';

/// Flutter web has no native WebView plugin. This keeps the official player in
/// an in-app iframe; it never opens a new browser tab or window.
class RedeCanaisWebView extends StatefulWidget {
  final String url;
  final ValueChanged<String>? onError;
  final VoidCallback? onLoaded;

  const RedeCanaisWebView({
    super.key,
    required this.url,
    this.onError,
    this.onLoaded,
  });

  @override
  State<RedeCanaisWebView> createState() => _RedeCanaisWebViewWebState();
}

class _RedeCanaisWebViewWebState extends State<RedeCanaisWebView> {
  static int _nextViewType = 0;

  late final String _viewType;
  html.IFrameElement? _frame;
  StreamSubscription<html.Event>? _loadSubscription;

  @override
  void initState() {
    super.initState();
    _viewType = 'rede_canais_official_${_nextViewType++}';
    ui.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final frame = html.IFrameElement()
        ..src = widget.url
        ..setAttribute(
          'allow',
          'autoplay; fullscreen; picture-in-picture; encrypted-media',
        )
        ..setAttribute('allowfullscreen', '')
        ..setAttribute(
          'sandbox',
          'allow-scripts allow-same-origin allow-forms allow-presentation',
        )
        ..setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
      _frame = frame;
      _loadSubscription = frame.onLoad.listen((_) {
        if (mounted) widget.onLoaded?.call();
      });
      return frame;
    });
  }

  @override
  void didUpdateWidget(covariant RedeCanaisWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _frame?.src = widget.url;
    }
  }

  @override
  void dispose() {
    unawaited(_loadSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
