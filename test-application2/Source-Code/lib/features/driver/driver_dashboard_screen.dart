import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../services/service_models.dart';

/// Driver home screen presenting an emergency hero banner, responsive
/// roadside assistance category grid, quick actions, and bottom navigation.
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
        title: const Row(
          children: [
            Icon(Icons.car_repair_outlined, size: 22),
            SizedBox(width: AppTokens.spaceSm),
            Text('BreakdownBuddy'),
          ],
        ),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              break;
            case 1:
              Navigator.of(context).pushNamed(AppRoutes.driverRequests);
            case 2:
              Navigator.of(context).pushNamed(AppRoutes.driverGuides);
            case 3:
              Navigator.of(context).pushNamed(AppRoutes.driverProfile);
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield),
            label: 'Safety',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              children: [
                // Hero banner
                Container(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.primary.withValues(alpha: 0.18),
                        theme.colorScheme.primary.withValues(alpha: 0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello, $name',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceXs),
                      Text(
                        'Stranded or need roadside help? Pick a category below to review estimates and request verified assistance.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      Wrap(
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppButton(
                            label: 'Request Assistance',
                            icon: Icons.sos_outlined,
                            onPressed: () => Navigator.of(context)
                                .pushNamed(AppRoutes.driverBooking),
                          ),
                          const StatusBadge(
                            label: 'Live availability verified per request',
                            tone: StatusTone.info,
                            icon: Icons.info_outline,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceLg),
                Text(
                  'Assistance Categories',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 720
                        ? 3
                        : constraints.maxWidth >= 460
                            ? 2
                            : 1;
                    final itemWidth = (constraints.maxWidth -
                            AppTokens.spaceSm * (columns - 1)) /
                        columns;
                    return Wrap(
                      spacing: AppTokens.spaceSm,
                      runSpacing: AppTokens.spaceSm,
                      children: ServiceCatalog.categories.map((category) {
                        return SizedBox(
                          width: itemWidth,
                          child: AppCard(
                            semanticLabel:
                                'Request ${category.title} assistance',
                            onTap: () {
                              if (onCategorySelected != null) {
                                onCategorySelected!(category);
                              } else {
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.driverBooking);
                              }
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(
                                          AppTokens.radiusSm,
                                        ),
                                      ),
                                      child: Icon(
                                        category.icon,
                                        size: 24,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                    const Spacer(),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                const SizedBox(height: AppTokens.spaceMd),
                                Text(
                                  category.title,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: AppTokens.spaceXs),
                                Text(
                                  category.shortDescription,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppTokens.spaceSm),
                                Text(
                                  category.priceLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: AppTokens.spaceLg),
                Text(
                  'Quick Tools',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                Wrap(
                  spacing: AppTokens.spaceSm,
                  runSpacing: AppTokens.spaceSm,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.directions_car_outlined, size: 18),
                      label: const Text('My Vehicles'),
                      onPressed: () => Navigator.of(context)
                          .pushNamed(AppRoutes.driverVehicles),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.location_on_outlined, size: 18),
                      label: const Text('Location & Map'),
                      onPressed: () => Navigator.of(context)
                          .pushNamed(AppRoutes.driverLocation),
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
                    ActionChip(
                      avatar: const Icon(Icons.payments_outlined, size: 18),
                      label: const Text('Payments'),
                      onPressed: () => Navigator.of(context)
                          .pushNamed(AppRoutes.driverPayments),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
