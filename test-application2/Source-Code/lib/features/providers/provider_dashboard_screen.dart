import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../booking/booking_models.dart';
import '../location/map_links.dart';
import '../notifications/notification_service.dart';
import '../services/service_models.dart';
import 'provider_models.dart';

class ProviderDashboardScreen extends StatelessWidget {
  const ProviderDashboardScreen({
    super.key,
    required this.authController,
    required this.providerRepository,
    required this.bookingRepository,
    this.notificationService,
  });

  final AuthController authController;
  final ProviderRepository providerRepository;
  final BookingRepository bookingRepository;
  final NotificationService? notificationService;

  @override
  Widget build(BuildContext context) {
    final uid = authController.session!.userId;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.build_circle_outlined, size: 22),
            SizedBox(width: AppTokens.spaceSm),
            Text('Provider Dashboard'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Provider profile',
            icon: const Icon(Icons.storefront_outlined),
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.providerProfile),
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
      body: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
          child: ListenableBuilder(
            listenable:
                Listenable.merge([providerRepository, bookingRepository]),
            builder: (context, _) {
              final profiles = providerRepository.allProviders
                  .where((p) => p.ownerUserId == uid)
                  .toList(growable: false);
              if (profiles.isEmpty) {
                return EmptyStateView(
                  icon: Icons.storefront_outlined,
                  title: 'Complete your provider profile',
                  message:
                      'Register your business details, service area, and supported categories before accepting roadside requests.',
                  actionLabel: 'Set Up Profile',
                  onAction: () => Navigator.of(context)
                      .pushNamed(AppRoutes.providerProfile),
                );
              }

              final profile = profiles.first;
              final isVerified = profile.verificationStatus ==
                  ProviderVerificationStatus.verified;
              final pending = bookingRepository
                  .listPendingForProviders()
                  .where(
                    (r) => profile.supportedServices.contains(r.serviceCategory),
                  )
                  .toList(growable: false);
              final assigned = bookingRepository.listAssignedToProvider(uid);

              return ListView(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppTokens.spaceMd),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          profile.businessName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          isVerified
                              ? (profile.isAvailable
                                  ? 'Available for new requests'
                                  : 'Currently unavailable')
                              : 'Pending admin verification',
                        ),
                        value: profile.isAvailable,
                        onChanged: (value) =>
                            providerRepository.updateOwnProfile(
                          actingUserId: uid,
                          providerId: profile.id,
                          isAvailable: value,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  Text(
                    'Eligible Open Requests',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  if (pending.isEmpty)
                    const AppCard(
                      child: Text('No eligible open requests right now.'),
                    )
                  else
                    ...pending.map((r) {
                      final cat = ServiceCatalog.byId(r.serviceCategory);
                      return Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppTokens.spaceSm),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${cat.title} · ${r.id}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text('Area: ${r.location.label}'),
                              Text(r.problemDescription),
                              const SizedBox(height: AppTokens.spaceSm),
                              AppButton(
                                label: isVerified
                                    ? 'Accept Request'
                                    : 'Verification required',
                                onPressed: isVerified
                                    ? () {
                                        bookingRepository.acceptRequest(
                                          requestId: r.id,
                                          providerId: profile.id,
                                          providerUserId: uid,
                                          isProviderVerified: true,
                                        );
                                        notificationService?.emit(
                                          recipientUserId: r.driverUserId,
                                          requestId: r.id,
                                          eventType: NotificationEventType
                                              .providerAssigned,
                                        );
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: AppTokens.spaceLg),
                  Text(
                    'Assigned Requests',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  if (assigned.isEmpty)
                    const AppCard(child: Text('No assigned requests yet.'))
                  else
                    ...assigned.map((r) {
                      final next = switch (r.status) {
                        RequestStatus.accepted => RequestStatus.enRoute,
                        RequestStatus.enRoute => RequestStatus.inProgress,
                        RequestStatus.inProgress => RequestStatus.completed,
                        _ => null,
                      };
                      return Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppTokens.spaceSm),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('${r.id} · ${r.vehicleLabel}'),
                                  StatusBadge(
                                    label: r.status.name.toUpperCase(),
                                    tone: r.status == RequestStatus.completed
                                        ? StatusTone.success
                                        : StatusTone.info,
                                  ),
                                ],
                              ),
                              Text('Location: ${r.location.label}'),
                              const SizedBox(height: AppTokens.spaceSm),
                              Wrap(
                                spacing: AppTokens.spaceSm,
                                children: [
                                  AppButton(
                                    label: 'Directions (Google Maps)',
                                    icon: Icons.directions_outlined,
                                    variant: AppButtonVariant.secondary,
                                    onPressed: () => MapLinks.openExternal(
                                      MapLinks.googleMapsDirectionsUri(
                                        destinationLabel: r.location.label,
                                        coordinates: r.location.coordinates,
                                      ),
                                    ),
                                  ),
                                  if (next != null)
                                    AppButton(
                                      label: 'Mark ${next.name}',
                                      onPressed: () {
                                        bookingRepository.transitionStatus(
                                          requestId: r.id,
                                          actorUserId: uid,
                                          nextStatus: next,
                                        );
                                        notificationService?.emit(
                                          recipientUserId: r.driverUserId,
                                          requestId: r.id,
                                          eventType:
                                              next == RequestStatus.completed
                                                  ? NotificationEventType
                                                      .serviceCompleted
                                                  : NotificationEventType
                                                      .statusUpdated,
                                          customDedupeSuffix: next.name,
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
