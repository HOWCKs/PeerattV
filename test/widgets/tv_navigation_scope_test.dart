import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/widgets/app_page_route.dart';

void main() {
  testWidgets('escopo TV permite voltar com Escape pelo Navigator',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              AppPageRoute<void>(
                builder: (_) => const Scaffold(
                  body: Center(child: Text('Rota Android TV')),
                ),
              ),
            ),
            child: const Text('Abrir rota'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir rota'));
    await tester.pumpAndSettle();
    expect(find.text('Rota Android TV'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Rota Android TV'), findsNothing);
  });
}
