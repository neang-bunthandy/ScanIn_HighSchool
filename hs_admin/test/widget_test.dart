import 'package:flutter_test/flutter_test.dart';
import 'package:hs_admin/core/app_routes.dart';
import 'package:hs_admin/main.dart';

void main() {
  testWidgets('App renders login screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ScanInHighSchoolAdminApp(initialRoute: AppRoutes.login),
    );
    expect(find.byType(ScanInHighSchoolAdminApp), findsOneWidget);
  });
}
