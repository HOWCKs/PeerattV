import 'package:flutter/material.dart';

class RedeCanaisWebView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          'O player oficial não está disponível nesta plataforma.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
      ),
    );
  }
}
