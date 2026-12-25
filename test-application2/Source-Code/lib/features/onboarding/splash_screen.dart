import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/state_views.dart';
import 'onboarding_store.dart';

/// App launch screen that routes based on onboarding completion and auth state.
///
/// Requests zero device permissions on startup.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onboardingStore,
    required this.isAuthenticated,
    this.role,
    this.onBeforeResolve,
    this.isAuthenticatedProvider,
    this.roleProvider,
  });

  final OnboardingStore onboardingStore;
  final bool isAuthenticated;
  final UserRole? role;
  final Future<void> Function()? onBeforeResolve;
  final bool Function()? isAuthenticatedProvider;
  final UserRole? Function()? roleProvider;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _resolveNextRoute();
  }

  Future<void> _resolveNextRoute() async {
    try {
      if (widget.onBeforeResolve != null) {
        await widget.onBeforeResolve!();
      }
      final completed = await widget.onboardingStore.hasCompletedOnboarding();
      if (!mounted) return;
      final authed =
          widget.isAuthenticatedProvider?.call() ?? widget.isAuthenticated;
      final currentRole = widget.roleProvider?.call() ?? widget.role;
      final target = authed && currentRole != null
          ? AppRoutes.homeForRole(currentRole)
          : (completed ? AppRoutes.login : AppRoutes.onboarding);
      Navigator.of(context).pushReplacementNamed(target);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to initialize app state. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: _error != null
            ? ErrorStateView(
                title: 'Startup issue',
                message: _error!,
                onRetry: () {
                  setState(() => _error = null);
                  _resolveNextRoute();
                },
              )
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.car_repair_outlined,
                        size: 64,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      Text(
                        'BreakdownBuddy',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      Text(
                        'Roadside assistance when you need it',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppTokens.spaceLg),
                      const CircularProgressIndicator(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
