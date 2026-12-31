import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/widgets/app_loading_indicator.dart';
import 'package:peerattv/widgets/loading_skeleton.dart';
import 'package:peerattv/widgets/loading_view.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 400,
        height: 600,
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets('full and inline variants render the shared indicator',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrap(const LoadingView(message: 'Carregando teste')),
    );

    expect(find.text('Carregando teste'), findsOneWidget);
    expect(find.byType(AppLoadingIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _wrap(const LoadingView(
        message: 'Procurando stream...',
        variant: LoadingViewVariant.inline,
      )),
    );

    expect(find.text('Procurando stream...'), findsOneWidget);
    expect(find.byType(AppLoadingIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('skeleton variant renders grid and list layouts',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrap(const LoadingView(
        message: 'Carregando GradeCanais...',
        variant: LoadingViewVariant.skeleton,
      )),
    );

    expect(find.text('Carregando GradeCanais...'), findsOneWidget);
    expect(find.byType(LoadingSkeleton), findsOneWidget);
    expect(find.byType(GridView), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _wrap(const LoadingView(
        message: 'Carregando canais IPTV...',
        variant: LoadingViewVariant.skeleton,
        isGrid: false,
      )),
    );

    expect(find.byType(LoadingSkeleton), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
