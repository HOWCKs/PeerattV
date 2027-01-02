import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/screens/kodi_diagnostics_screen.dart';
import 'package:peerattv/services/kodi/kodi_diagnostics.dart';
import 'package:peerattv/services/kodi/kodi_types.dart';

void main() {
  testWidgets('tela mostra runtime e compartilha o texto exportado',
      (tester) async {
    final store = KodiDiagnosticStore();
    store.runtimeStarted();
    store.recordError(
      const KodiBridgeException('network', 'Falha de teste.'),
      operation: 'start',
    );
    String? sharedText;

    await tester.pumpWidget(
      MaterialApp(
        home: KodiDiagnosticsScreen(
          store: store,
          shareLogs: (text) async {
            sharedText = text;
          },
        ),
      ),
    );

    expect(find.textContaining('Runtime:'), findsOneWidget);
    expect(find.textContaining('Falha de teste.'), findsWidgets);

    await tester.tap(find.text('Compartilhar logs'));
    await tester.pump();
    expect(sharedText, isNotNull);
    expect(sharedText, contains('Falha de teste.'));

    // Cancela o ticker periódico antes de finalizar o teste.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
