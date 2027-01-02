import 'package:flutter/material.dart';

import 'tv_navigation_scope.dart';

class AppPageRoute<T> extends MaterialPageRoute<T> {
  AppPageRoute({required WidgetBuilder builder, RouteSettings? settings})
      : super(
          builder: (context) => TvNavigationScope(child: builder(context)),
          settings: settings,
        );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fade = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final slide = Tween<Offset>(
      begin: const Offset(0.035, 0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
    );

    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }
}
