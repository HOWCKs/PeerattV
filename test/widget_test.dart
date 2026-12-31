import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App smoke test com GradeCanais e Assistir na home',
      (WidgetTester tester) async {
    await tester.pumpWidget(const PeerattVApp());
    await tester.pump();

    expect(find.text('PeerattV'), findsOneWidget);
    expect(find.text('GradeCanais'), findsOneWidget);
    expect(find.text('Assistir'), findsOneWidget);
    expect(find.text('RedeCanais'), findsNothing);
  });
}
