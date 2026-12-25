import 'package:material_ui/material_ui.dart';

import 'core/navigation/app_router.dart';
import 'core/navigation/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_screens.dart';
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
    this.authController,
  });

  final OnboardingStore? onboardingStore;
  final AuthController? authController;

  @override
  State<BreakdownBuddyApp> createState() => _BreakdownBuddyAppState();
}

class _BreakdownBuddyAppState extends State<BreakdownBuddyApp> {
  late final OnboardingStore _onboardingStore =
      widget.onboardingStore ?? InMemoryOnboardingStore();

  late final AuthController _authController = widget.authController ??
      AuthController(repository: LocalAuthRepository());

  late final AppRouter _router = AppRouter(
    authProvider: () => RouteAuthContext(
      isAuthenticated: _authController.isAuthenticated,
      role: _authController.session?.role,
    ),
    overrides: {
      AppRoutes.splash: (_) => SplashScreen(
            onboardingStore: _onboardingStore,
            isAuthenticated: _authController.isAuthenticated,
            role: _authController.session?.role,
          ),
      AppRoutes.onboarding: (_) => OnboardingScreen(
            onboardingStore: _onboardingStore,
          ),
      AppRoutes.login: (_) => LoginScreen(authController: _authController),
      AppRoutes.register: (_) =>
          RegisterScreen(authController: _authController),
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
