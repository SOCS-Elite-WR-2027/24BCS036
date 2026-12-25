import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../services/service_models.dart';

/// Driver home screen presenting configured roadside assistance categories
/// and honest availability labels (no fabricated provider counts or stats).
class DriverDashboardScreen extends StatelessWidget {
  const DriverDashboardScreen({
    super.key,
    required this.authController,
    this.onCategorySelected,
  });

  final AuthController authController;
  final ValueChanged<AssistanceCategory>? onCategorySelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = authController.session?.fullName ?? 'Driver';

    return Scaffold(
      appBar: AppBar(
        title: const Text('BreakdownBuddy'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.driverNotifications),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authController.logout();
              if (!context.mounted) return;
              Navigator.of(context)
                  .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          children: [
            Text(
              'Hello, $name',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppTokens.spaceXs),
            const StatusBadge(
              label: 'Live provider availability is verified per request',
              tone: StatusTone.neutral,
              icon: Icons.info_outline,
            ),
            const SizedBox(height: AppTokens.spaceLg),
            Text(
              'Assistance Categories',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            ...ServiceCatalog.categories.map(
              (category) => Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
                child: AppCard(
                  semanticLabel: 'Request ${category.title} assistance',
                  onTap: () {
                    if (onCategorySelected != null) {
                      onCategorySelected!(category);
                    } else {
                      Navigator.of(context).pushNamed(AppRoutes.driverBooking);
                    }
                  },
                  child: Row(
                    children: [
                      Icon(
                        category.icon,
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: AppTokens.spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              category.shortDescription,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            Text(
              'Quick Access',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            Wrap(
              spacing: AppTokens.spaceSm,
              runSpacing: AppTokens.spaceSm,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.person_outline, size: 18),
                  label: const Text('Profile'),
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.driverProfile),
                ),
                ActionChip(
                  avatar: const Icon(Icons.directions_car_outlined, size: 18),
                  label: const Text('Vehicles'),
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.driverVehicles),
                ),
                ActionChip(
                  avatar: const Icon(Icons.history, size: 18),
                  label: const Text('Requests'),
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.driverRequests),
                ),
                ActionChip(
                  avatar: const Icon(Icons.contact_phone_outlined, size: 18),
                  label: const Text('Emergency Contacts'),
                  onPressed: () => Navigator.of(context)
                      .pushNamed(AppRoutes.driverEmergencyContacts),
                ),
                ActionChip(
                  avatar: const Icon(Icons.menu_book_outlined, size: 18),
                  label: const Text('Safety Guides'),
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.driverGuides),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
