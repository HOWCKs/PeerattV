import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

/// Produces the platform's real click sound for navigation and quick actions.
/// Platforms without system sounds simply remain silent.
class NavigationFeedback {
  static Future<void> play() async {
    try {
      await SystemSound.play(SystemSoundType.click);
    } catch (_) {
      // SystemSound is not available on every platform or test environment.
    }
  }

  static void click() => unawaited(play());
}

/// Plays feedback for route navigation, including back and replacement routes.
class NavigationFeedbackObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) NavigationFeedback.click();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    NavigationFeedback.click();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    NavigationFeedback.click();
  }
}
