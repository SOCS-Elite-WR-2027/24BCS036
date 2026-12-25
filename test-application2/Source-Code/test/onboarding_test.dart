import 'package:breakdown_buddy/core/navigation/app_router.dart';
import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/features/onboarding/onboarding_screen.dart';
import 'package:breakdown_buddy/features/onboarding/onboarding_store.dart';
import 'package:breakdown_buddy/features/onboarding/splash_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('first launch routes splash to onboarding', (tester) async {
    final store = InMemoryOnboardingStore();
    final router = AppRouter(
      authProvider: () => const RouteAuthContext(isAuthenticated: false),
      overrides: {
        AppRoutes.splash: (_) => SplashScreen(
              onboardingStore: store,
              isAuthenticated: false,
            ),
        AppRoutes.onboarding: (_) => OnboardingScreen(onboardingStore: store),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.splash,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Roadside Assistance Categories'), findsOneWidget);
  });

  testWidgets('returning launch skips onboarding to login', (tester) async {
    final store = InMemoryOnboardingStore();
    await store.setCompleted(true);
    final router = AppRouter(
      authProvider: () => const RouteAuthContext(isAuthenticated: false),
      overrides: {
        AppRoutes.splash: (_) => SplashScreen(
              onboardingStore: store,
              isAuthenticated: false,
            ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.splash,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('completing onboarding persists completion and opens register',
      (tester) async {
    final store = InMemoryOnboardingStore();
    final router = AppRouter(
      authProvider: () => const RouteAuthContext(isAuthenticated: false),
      overrides: {
        AppRoutes.onboarding: (_) => OnboardingScreen(onboardingStore: store),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.onboarding,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(await store.hasCompletedOnboarding(), isTrue);
    expect(find.text('Create Account'), findsOneWidget);
  });
}
