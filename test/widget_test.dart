import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App smoke test com as duas choices da home', (WidgetTester tester) async {
    await tester.pumpWidget(const PeerattVApp());

    expect(find.text('PeerattV'), findsOneWidget);
    expect(find.text('RedeCanais'), findsOneWidget);
    expect(find.text('Assistir'), findsOneWidget);
  });
}
