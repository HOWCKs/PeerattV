import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PeerattVApp());
    expect(find.text('PeerattV'), findsOneWidget);
  });
}
