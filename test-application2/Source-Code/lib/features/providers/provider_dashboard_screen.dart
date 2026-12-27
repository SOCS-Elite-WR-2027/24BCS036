import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../booking/booking_models.dart';
import '../location/location_models.dart';
import '../location/map_links.dart';
import '../notifications/notification_service.dart';
import '../services/service_models.dart';
import '../tracking/tracking_service.dart';
import 'provider_models.dart';

class ProviderDashboardScreen extends StatelessWidget {
  const ProviderDashboardScreen({
    super.key,
    required this.authController,
    required this.providerRepository,
    required this.bookingRepository,
    this.notificationService,
    this.trackingService,
    this.locationService,
  });

  final AuthController authController;
  final ProviderRepository providerRepository;
  final BookingRepository bookingRepository;
  final NotificationService? notificationService;
  final TrackingService? trackingService;
  final LocationService? locationService;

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
                  .listPendingForProviders(providerId: profile.id)
                  .where(
                    (r) => profile.supportedServices.contains(r.serviceCategory),
                  )
                  .toList(growable: false);
              final allAssigned =
                  bookingRepository.listAssignedToProvider(uid);
              final activeAssigned =
                  allAssigned.where((r) => r.isActive).toList(growable: false);
              final completedHistory = allAssigned
                  .where((r) => !r.isActive)
                  .toList(growable: false);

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
                              Text(
                                'Customer: ${r.driverName.isEmpty ? r.driverUserId : r.driverName} · ${r.vehicleLabel}',
                              ),
                              Text('Area: ${r.location.label}'),
                              Text(r.problemDescription),
                              const SizedBox(height: AppTokens.spaceSm),
                              Wrap(
                                spacing: AppTokens.spaceSm,
                                children: [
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
                                  AppButton(
                                    label: 'Reject',
                                    variant: AppButtonVariant.text,
                                    onPressed: () {
                                      bookingRepository.rejectRequest(
                                        requestId: r.id,
                                        providerId: profile.id,
                                        providerUserId: uid,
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
                  const SizedBox(height: AppTokens.spaceLg),
                  Text(
                    'Active Assigned Requests',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  if (activeAssigned.isEmpty)
                    const AppCard(child: Text('No active assigned requests.'))
                  else
                    ...activeAssigned.map((r) {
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
                                    tone: StatusTone.info,
                                  ),
                                ],
                              ),
                              Text(
                                'Customer: ${r.driverName.isEmpty ? r.driverUserId : r.driverName}',
                              ),
                              Text('Location: ${r.location.label}'),
                              const SizedBox(height: AppTokens.spaceSm),
                              Wrap(
                                spacing: AppTokens.spaceSm,
                                runSpacing: AppTokens.spaceSm,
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
                                  if (trackingService != null &&
                                      locationService != null)
                                    AppButton(
                                      label: 'Send GPS Update',
                                      icon: Icons.my_location,
                                      variant: AppButtonVariant.secondary,
                                      onPressed: () async {
                                        final res = await locationService!
                                            .requestCurrentLocation();
                                        final coords = res.location?.coordinates;
                                        if (coords != null) {
                                          trackingService!.recordProviderUpdate(
                                            request: r,
                                            actingProviderUserId: uid,
                                            providerLocation: coords,
                                            providerConsentGranted: true,
                                          );
                                        }
                                      },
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
                  const SizedBox(height: AppTokens.spaceLg),
                  Text(
                    'Completed & Cancelled History',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  if (completedHistory.isEmpty)
                    const AppCard(child: Text('No completed jobs yet.'))
                  else
                    ...completedHistory.map(
                      (r) => Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppTokens.spaceSm),
                        child: AppCard(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${r.id} · ${r.vehicleLabel} · ${r.location.label}',
                                ),
                              ),
                              StatusBadge(
                                label: r.status.name.toUpperCase(),
                                tone: r.status == RequestStatus.completed
                                    ? StatusTone.success
                                    : StatusTone.danger,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
