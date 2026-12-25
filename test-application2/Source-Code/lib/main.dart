import 'package:material_ui/material_ui.dart';

import 'core/navigation/app_router.dart';
import 'core/navigation/app_routes.dart';
import 'core/theme/app_theme.dart';

void main() {
  runApp(const BreakdownBuddyApp());
}

class BreakdownBuddyApp extends StatelessWidget {
  const BreakdownBuddyApp({super.key});

  static final AppRouter _router = AppRouter(
    authProvider: () => const RouteAuthContext(isAuthenticated: false),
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
