import 'package:breakdown_buddy/core/navigation/app_router.dart';
import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('unauthenticated user is redirected from protected driver route',
      (tester) async {
    final router = AppRouter(
      authProvider: () => const RouteAuthContext(isAuthenticated: false),
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.driverDashboard,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );

    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('driver cannot open admin route', (tester) async {
    final router = AppRouter(
      authProvider: () => const RouteAuthContext(
        isAuthenticated: true,
        role: UserRole.driver,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.adminDashboard,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );

    expect(find.text('Access Restricted'), findsOneWidget);
    expect(find.textContaining('Administrator'), findsOneWidget);
  });

  testWidgets('unauthenticated user on unknown route redirects to Sign In',
      (tester) async {
    final router = AppRouter(
      authProvider: () => const RouteAuthContext(isAuthenticated: false),
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/does-not-exist',
        onGenerateRoute: router.onGenerateRoute,
      ),
    );

    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('authenticated user on unknown route sees NotFoundScreen',
      (tester) async {
    final authedRouter = AppRouter(
      authProvider: () => const RouteAuthContext(
        isAuthenticated: true,
        role: UserRole.driver,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/does-not-exist',
        onGenerateRoute: authedRouter.onGenerateRoute,
      ),
    );

    expect(find.text('Page Not Found'), findsOneWidget);
  });
}
