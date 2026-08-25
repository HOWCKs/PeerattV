import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PeerattVApp());
    expect(find.textContaining('PeerattV'), findsOneWidget);
  });
}
