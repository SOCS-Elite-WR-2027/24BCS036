import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/providers/provider_profile_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('provider registration starts as pending verification',
      (tester) async {
    final auth = AuthController(repository: LocalAuthRepository());
    await auth.register(
      fullName: 'Sam Provider',
      email: 'sam@example.com',
      password: 'Password123!',
      role: UserRole.provider,
    );
    final providers = ProviderRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: ProviderProfileScreen(
          authController: auth,
          providerRepository: providers,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Business name'),
      'Sam Roadside',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contact phone'),
      '9876543210',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Service area'),
      'North Zone',
    );
    await tester.tap(find.text('Register Provider'));
    await tester.pump();

    expect(providers.allProviders.length, 1);
    expect(
      providers.allProviders.first.verificationStatus,
      ProviderVerificationStatus.pending,
    );
  });
}
