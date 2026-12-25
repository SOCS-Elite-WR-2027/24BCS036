import 'package:material_ui/material_ui.dart';

import 'core/navigation/app_router.dart';
import 'core/navigation/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/onboarding_store.dart';
import 'features/onboarding/splash_screen.dart';

void main() {
  runApp(const BreakdownBuddyApp());
}

class BreakdownBuddyApp extends StatefulWidget {
  const BreakdownBuddyApp({
    super.key,
    this.onboardingStore,
  });

  final OnboardingStore? onboardingStore;

  @override
  State<BreakdownBuddyApp> createState() => _BreakdownBuddyAppState();
}

class _BreakdownBuddyAppState extends State<BreakdownBuddyApp> {
  late final OnboardingStore _onboardingStore =
      widget.onboardingStore ?? InMemoryOnboardingStore();

  late final AppRouter _router = AppRouter(
    authProvider: () => const RouteAuthContext(isAuthenticated: false),
    overrides: {
      AppRoutes.splash: (_) => SplashScreen(
            onboardingStore: _onboardingStore,
            isAuthenticated: false,
          ),
      AppRoutes.onboarding: (_) => OnboardingScreen(
            onboardingStore: _onboardingStore,
          ),
    },
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BreakdownBuddy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      initialRoute: AppRoutes.splash,
      onGenerateRoute: _router.onGenerateRoute,
    );
  }
}
