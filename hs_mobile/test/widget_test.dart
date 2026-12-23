import 'package:flutter_test/flutter_test.dart';
import 'package:hs_mobile/main.dart';

void main() {
  testWidgets('ScanIn High School mobile app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ScanInApp());
    expect(find.byType(ScanInApp), findsOneWidget);
  });
}
