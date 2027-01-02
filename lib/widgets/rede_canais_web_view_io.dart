import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/rede_canais_player_url.dart';
import 'loading_view.dart';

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
  State<RedeCanaisWebView> createState() => _RedeCanaisWebViewState();
}

class _RedeCanaisWebViewState extends State<RedeCanaisWebView> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (request.url == 'about:blank') {
              return NavigationDecision.navigate;
            }
            final uri = Uri.tryParse(request.url);
            if (uri != null && RedeCanaisPlayerUrl.isOfficialUri(uri)) {
              return NavigationDecision.navigate;
            }
            _handleError('O player oficial bloqueou uma navegação externa.');
            return NavigationDecision.prevent;
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _isLoading = true;
              _hasError = false;
              _errorMessage = null;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => _isLoading = false);
            widget.onLoaded?.call();
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame != true) return;
            _handleError(
              error.description ??
                  'O player oficial não pôde ser carregado. Tente novamente.',
            );
          },
        ),
      );
      if (!mounted) return;
      await _controller.loadRequest(Uri.parse(widget.url));
    } catch (error) {
      _handleError('Não foi possível abrir o player oficial: $error');
    }
  }

  void _handleError(String message) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _hasError = true;
      _errorMessage = message;
    });
    widget.onError?.call(message);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _controller),
        if (_isLoading)
          Container(
            color: Colors.black,
            child: const LoadingView(
              message: 'Abrindo player oficial do RedeCanais...',
              variant: LoadingViewVariant.inline,
            ),
          ),
        if (_hasError && _errorMessage != null)
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orangeAccent),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}
