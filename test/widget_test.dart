import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App abre no MainMenuScreen (estilo Kodi)', (WidgetTester tester) async {
    await tester.pumpWidget(const PeerattVApp());
    // Provider de settings carrega async no arranque; pump até estabilizar.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('PeerattV'), findsOneWidget);
    expect(find.text('TV ao Vivo'), findsOneWidget);
    expect(find.text('Listas M3U'), findsOneWidget);
    expect(find.text('Add-ons'), findsOneWidget);
    expect(find.text('Favoritos'), findsOneWidget);
    expect(find.text('Sobre'), findsOneWidget);
  });

  testWidgets('Menu navega para o Gerenciador de M3U', (WidgetTester tester) async {
    await tester.pumpWidget(const PeerattVApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 800));

    await tester.tap(find.text('Listas M3U'));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Gerenciador de M3U'), findsOneWidget);
    expect(find.text('Nenhuma lista M3U'), findsOneWidget);
  });
}
