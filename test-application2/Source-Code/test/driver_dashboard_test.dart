import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/driver/driver_dashboard_screen.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('driver dashboard renders all 5 configured categories honestly',
      (tester) async {
    final auth = AuthController(repository: LocalAuthRepository());
    await auth.register(
      fullName: 'Riya Driver',
      email: 'riya@example.com',
      password: 'Password123!',
    );

    ServiceCategoryId? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: DriverDashboardScreen(
          authController: auth,
          onCategorySelected: (c) => selected = c.id,
        ),
      ),
    );

    expect(find.text('Hello, Riya Driver'), findsOneWidget);
    for (final c in ServiceCatalog.categories) {
      expect(find.text(c.title), findsOneWidget);
    }

    await tester.ensureVisible(find.text('Towing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Towing'));
    expect(selected, ServiceCategoryId.towing);
  });
}
