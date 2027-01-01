import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App smoke test com GradeCanais, Assistir e Kodi na home',
      (WidgetTester tester) async {
    await tester.pumpWidget(const PeerattVApp());
    await tester.pump();

    expect(find.text('PeerattV'), findsOneWidget);
    expect(find.text('GradeCanais'), findsOneWidget);
    expect(find.text('Assistir'), findsOneWidget);
    expect(find.text('Kodi Isolado'), findsOneWidget);
    expect(find.text('RedeCanais'), findsNothing);
  });

  testWidgets('Cartão Kodi abre a tela de controle', (tester) async {
    await tester.pumpWidget(const PeerattVApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(find.text('Kodi Isolado'));
    await tester.tap(find.text('Kodi Isolado'));
    await tester.pumpAndSettle();

    expect(find.text('Kodi no seu PeerattV'), findsOneWidget);
    expect(find.text('Abrir Kodi'), findsOneWidget);
    expect(find.text('Verificar runtime'), findsOneWidget);
  });
}
