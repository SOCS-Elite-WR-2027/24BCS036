import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/state_views.dart';
import 'app_routes.dart';

/// Auth snapshot passed to [AppRouter] for protected-route boundaries.
class RouteAuthContext {
  const RouteAuthContext({
    required this.isAuthenticated,
    this.role,
  });

  final bool isAuthenticated;
  final UserRole? role;
}

/// Centralized route generator enforcing auth and role boundaries.
class AppRouter {
  const AppRouter({
    required this.authProvider,
    this.overrides = const {},
  });

  final RouteAuthContext Function() authProvider;
  final Map<String, WidgetBuilder> overrides;

  Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final name = settings.name ?? AppRoutes.splash;
    final auth = authProvider();

    // Protected route check
    if (!AppRoutes.publicRoutes.contains(name) && !auth.isAuthenticated) {
      return _page(
        const RouteSettings(name: AppRoutes.login),
        _buildScreen(AppRoutes.login, auth),
      );
    }

    // Role boundary check
    if (auth.isAuthenticated && auth.role != null) {
      if (AppRoutes.isProviderRoute(name) &&
          auth.role != UserRole.provider &&
          auth.role != UserRole.admin) {
        return _page(
          settings,
          const _AccessDeniedScreen(requiredRole: 'Service Provider'),
        );
      }
      if (AppRoutes.isAdminRoute(name) && auth.role != UserRole.admin) {
        return _page(
          settings,
          const _AccessDeniedScreen(requiredRole: 'Administrator'),
        );
      }
    }

    return _page(settings, _buildScreen(name, auth));
  }

  Widget _buildScreen(String name, RouteAuthContext auth) {
    final override = overrides[name];
    if (override != null) {
      return Builder(builder: override);
    }

    return switch (name) {
      AppRoutes.splash => const _PlannedScreen(
          title: 'BreakdownBuddy',
          routeName: AppRoutes.splash,
          description: 'App launch and splash screen.',
        ),
      AppRoutes.onboarding => const _PlannedScreen(
          title: 'Welcome',
          routeName: AppRoutes.onboarding,
          description: 'Onboarding flow for roadside assistance categories.',
        ),
      AppRoutes.login => const _PlannedScreen(
          title: 'Sign In',
          routeName: AppRoutes.login,
          description: 'Authentication entry point.',
        ),
      AppRoutes.adminLogin => const _PlannedScreen(
          title: 'Admin Sign In',
          routeName: AppRoutes.adminLogin,
          description: 'Administrator authentication entry point.',
        ),
      AppRoutes.register => const _PlannedScreen(
          title: 'Create Account',
          routeName: AppRoutes.register,
          description: 'Driver and provider registration.',
        ),
      AppRoutes.driverDashboard => const _PlannedScreen(
          title: 'Driver Dashboard',
          routeName: AppRoutes.driverDashboard,
          description: 'Main roadside assistance home screen.',
        ),
      AppRoutes.driverProfile => const _PlannedScreen(
          title: 'Profile',
          routeName: AppRoutes.driverProfile,
          description: 'Driver account details.',
        ),
      AppRoutes.driverVehicles => const _PlannedScreen(
          title: 'My Vehicles',
          routeName: AppRoutes.driverVehicles,
          description: 'Manage registered vehicles.',
        ),
      AppRoutes.driverLocation => const _PlannedScreen(
          title: 'Location & Map',
          routeName: AppRoutes.driverLocation,
          description: 'GPS permission and manual location selection.',
        ),
      AppRoutes.driverProviders => const _PlannedScreen(
          title: 'Nearby Providers',
          routeName: AppRoutes.driverProviders,
          description: 'Eligible roadside assistance providers.',
        ),
      AppRoutes.driverPricing => const _PlannedScreen(
          title: 'Service Details & Pricing',
          routeName: AppRoutes.driverPricing,
          description: 'Service inclusions and estimate labels.',
        ),
      AppRoutes.driverBooking => const _PlannedScreen(
          title: 'Request Assistance',
          routeName: AppRoutes.driverBooking,
          description: 'Roadside assistance booking workflow.',
        ),
      AppRoutes.driverRequests => const _PlannedScreen(
          title: 'Assistance Requests',
          routeName: AppRoutes.driverRequests,
          description: 'Active and past roadside requests.',
        ),
      AppRoutes.driverTracking => const _PlannedScreen(
          title: 'Tracking & ETA',
          routeName: AppRoutes.driverTracking,
          description: 'Authorized provider tracking and ETA.',
        ),
      AppRoutes.driverEmergencyContacts => const _PlannedScreen(
          title: 'Emergency Contacts',
          routeName: AppRoutes.driverEmergencyContacts,
          description: 'User-managed emergency contacts.',
        ),
      AppRoutes.driverGuides => const _PlannedScreen(
          title: 'Troubleshooting Guides',
          routeName: AppRoutes.driverGuides,
          description: 'Safe first-step roadside guidance.',
        ),
      AppRoutes.driverNotifications => const _PlannedScreen(
          title: 'Notifications',
          routeName: AppRoutes.driverNotifications,
          description: 'Request status alerts and updates.',
        ),
      AppRoutes.driverPayments => const _PlannedScreen(
          title: 'Payments',
          routeName: AppRoutes.driverPayments,
          description: 'Payment provider not configured in this build.',
        ),
      AppRoutes.providerDashboard => const _PlannedScreen(
          title: 'Provider Dashboard',
          routeName: AppRoutes.providerDashboard,
          description: 'Availability and assigned assistance requests.',
        ),
      AppRoutes.providerProfile => const _PlannedScreen(
          title: 'Provider Profile',
          routeName: AppRoutes.providerProfile,
          description: 'Coverage areas and verification status.',
        ),
      AppRoutes.adminDashboard => const _PlannedScreen(
          title: 'Admin Console',
          routeName: AppRoutes.adminDashboard,
          description: 'Operational oversight and category management.',
        ),
      _ => NotFoundScreen(routeName: name),
    };
  }

  MaterialPageRoute<dynamic> _page(RouteSettings settings, Widget child) {
    return MaterialPageRoute<dynamic>(
      settings: settings,
      builder: (_) => child,
    );
  }
}

class _PlannedScreen extends StatelessWidget {
  const _PlannedScreen({
    required this.title,
    required this.routeName,
    required this.description,
  });

  final String title;
  final String routeName;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StatusBadge(
                label: 'Scheduled for upcoming phase',
                tone: StatusTone.neutral,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Text(description),
              const SizedBox(height: AppTokens.spaceXs),
              Text(
                'Route: $routeName',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessDeniedScreen extends StatelessWidget {
  const _AccessDeniedScreen({required this.requiredRole});

  final String requiredRole;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Access Restricted')),
      body: ErrorStateView(
        title: 'Permission required',
        message: 'This section requires the $requiredRole role.',
        onRetry: () => Navigator.of(context).maybePop(),
        retryLabel: 'Go back',
      ),
    );
  }
}

/// Displayed when navigating to an unknown route.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, required this.routeName});

  final String routeName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_outlined, size: 48),
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                'No route registered for "$routeName".',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              AppButton(
                label: 'Return home',
                onPressed: () => Navigator.of(context)
                    .pushNamedAndRemoveUntil(AppRoutes.splash, (_) => false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
