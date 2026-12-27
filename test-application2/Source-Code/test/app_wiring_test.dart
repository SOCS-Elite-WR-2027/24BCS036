import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/core/storage/key_value_storage.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/onboarding/onboarding_store.dart';
import 'package:breakdown_buddy/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('authenticated provider opens real ProviderDashboardScreen',
      (tester) async {
    final onboarding = InMemoryOnboardingStore();
    await onboarding.setCompleted(true);
    final auth = AuthController(repository: LocalAuthRepository());
    await auth.register(
      fullName: 'Pro User',
      email: 'pro@wiring.example',
      password: 'Password123!',
      role: UserRole.provider,
    );

    await tester.pumpWidget(
      BreakdownBuddyApp(
        onboardingStore: onboarding,
        authController: auth,
        storage: MemoryKeyValueStorage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Complete your provider profile'), findsOneWidget);
    expect(find.text('Scheduled for upcoming phase'), findsNothing);
  });
}
