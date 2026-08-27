/// SnackBars padronizados do app (sucesso/erro/info) com feedback tátil.
library;

import 'package:flutter/material.dart';

import '../utils/haptics.dart';

class AppSnack {
  AppSnack._();

  static void success(BuildContext context, String message) {
    Haptics.success();
    _show(context, message, const Color(0xFF00695C), Icons.check_circle_rounded);
  }

  static void error(BuildContext context, String message) {
    Haptics.error();
    _show(context, message, const Color(0xFF7A2E2E), Icons.error_outline_rounded);
  }

  static void info(BuildContext context, String message) {
    _show(context, message, const Color(0xFF2A2A2E), Icons.info_outline_rounded);
  }

  static void _show(
      BuildContext context, String message, Color color, IconData icon) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 12.5, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
