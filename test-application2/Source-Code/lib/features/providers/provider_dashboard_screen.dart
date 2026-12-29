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

class ProviderDashboardScreen extends StatefulWidget {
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
  State<ProviderDashboardScreen> createState() =>
      _ProviderDashboardScreenState();
}

class _ProviderDashboardScreenState extends State<ProviderDashboardScreen> {
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    if (widget.providerRepository.hasRemoteApi) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
  }

  Future<void> _refresh() async {
    setState(() => _isRefreshing = true);
    try {
      await widget.providerRepository.refresh();
      await widget.bookingRepository.refresh();
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  void _showFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.authController.session;
    if (session == null || session.isExpired()) {
      return Scaffold(
        appBar: AppBar(title: const Text('Provider Dashboard')),
        body: ErrorStateView(
          title: 'Session expired',
          message: 'Please sign in again to manage roadside requests.',
          retryLabel: 'Sign In',
          onRetry: () => Navigator.of(context)
              .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false),
        ),
      );
    }

    final uid = session.userId;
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
            tooltip: 'Refresh dashboard',
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : _refresh,
          ),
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
              await widget.authController.logout();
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
            listenable: Listenable.merge(
              [widget.providerRepository, widget.bookingRepository],
            ),
            builder: (context, _) {
              final profiles = widget.providerRepository.allProviders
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
              final canAccept = isVerified && profile.isAvailable;

              final (statusLabel, statusTone) = switch (
                  profile.verificationStatus) {
                ProviderVerificationStatus.verified => (
                    'Verified',
                    StatusTone.success,
                  ),
                ProviderVerificationStatus.rejected => (
                    'Rejected',
                    StatusTone.danger,
                  ),
                ProviderVerificationStatus.suspended => (
                    'Suspended',
                    StatusTone.danger,
                  ),
                ProviderVerificationStatus.pending => (
                    'Pending verification',
                    StatusTone.warning,
                  ),
              };

              final pending = widget.bookingRepository
                  .listPendingForProviders(providerId: profile.id)
                  .where(
                    (r) => profile.supportedServices.contains(r.serviceCategory),
                  )
                  .toList(growable: false);
              final allAssigned =
                  widget.bookingRepository.listAssignedToProvider(uid);
              final activeAssigned =
                  allAssigned.where((r) => r.isActive).toList(growable: false);
              final completedJobs = allAssigned
                  .where((r) => r.status == RequestStatus.completed)
                  .toList(growable: false);
              final cancelledJobs = allAssigned
                  .where((r) => r.status == RequestStatus.cancelled)
                  .toList(growable: false);

              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.all(AppTokens.spaceMd),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppTokens.spaceMd),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                        border: Border.all(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusBadge(label: statusLabel, tone: statusTone),
                          const SizedBox(height: AppTokens.spaceXs),
                          Material(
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
                                    : 'Admin approval required before going online',
                              ),
                              value: isVerified && profile.isAvailable,
                              onChanged: isVerified
                                  ? (value) {
                                      try {
                                        widget.providerRepository
                                            .updateOwnProfile(
                                          actingUserId: uid,
                                          providerId: profile.id,
                                          isAvailable: value,
                                        );
                                      } catch (e) {
                                        _showFeedback('$e', isError: true);
                                      }
                                    }
                                  : null,
                            ),
                          ),
                        ],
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
                        final acceptLabel = !isVerified
                            ? 'Verification required'
                            : (!profile.isAvailable
                                ? 'Go available to accept'
                                : 'Accept Request');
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
                                    Text(
                                      '${cat.title} · ${r.id}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    StatusBadge(
                                      label: r.status.name.toUpperCase(),
                                      tone: StatusTone.warning,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppTokens.spaceXs),
                                Text(
                                  'Customer: ${r.driverName.isEmpty ? r.driverUserId : r.driverName} · ${r.vehicleLabel}',
                                ),
                                Text('Location: ${r.location.label}'),
                                Text(r.problemDescription),
                                const SizedBox(height: AppTokens.spaceSm),
                                Wrap(
                                  spacing: AppTokens.spaceSm,
                                  children: [
                                    AppButton(
                                      label: acceptLabel,
                                      onPressed: canAccept
                                          ? () {
                                              try {
                                                widget.bookingRepository
                                                    .acceptRequest(
                                                  requestId: r.id,
                                                  providerId: profile.id,
                                                  providerUserId: uid,
                                                  isProviderVerified: true,
                                                );
                                                widget.notificationService
                                                    ?.emit(
                                                  recipientUserId:
                                                      r.driverUserId,
                                                  requestId: r.id,
                                                  eventType:
                                                      NotificationEventType
                                                          .providerAssigned,
                                                );
                                                _showFeedback(
                                                  'Request ${r.id} accepted.',
                                                );
                                              } catch (e) {
                                                _showFeedback(
                                                  '$e',
                                                  isError: true,
                                                );
                                              }
                                            }
                                          : null,
                                    ),
                                    AppButton(
                                      label: 'Reject',
                                      variant: AppButtonVariant.text,
                                      onPressed: () {
                                        try {
                                          widget.bookingRepository
                                              .rejectRequest(
                                            requestId: r.id,
                                            providerId: profile.id,
                                            providerUserId: uid,
                                          );
                                          _showFeedback(
                                            'Request ${r.id} rejected.',
                                          );
                                        } catch (e) {
                                          _showFeedback('$e', isError: true);
                                        }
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
                                    if (widget.trackingService != null &&
                                        widget.locationService != null)
                                      AppButton(
                                        label: 'Send GPS Update',
                                        icon: Icons.my_location,
                                        variant: AppButtonVariant.secondary,
                                        onPressed: () async {
                                          final res = await widget
                                              .locationService!
                                              .requestCurrentLocation();
                                          final coords =
                                              res.location?.coordinates;
                                          if (coords != null) {
                                            widget.trackingService!
                                                .recordProviderUpdate(
                                              request: r,
                                              actingProviderUserId: uid,
                                              providerLocation: coords,
                                              providerConsentGranted: true,
                                            );
                                            _showFeedback(
                                              'GPS location updated for ${r.id}.',
                                            );
                                          } else {
                                            _showFeedback(
                                              res.message ??
                                                  'GPS coordinates unavailable.',
                                              isError: true,
                                            );
                                          }
                                        },
                                      ),
                                    if (next != null)
                                      AppButton(
                                        label: 'Mark ${next.name}',
                                        onPressed: () {
                                          try {
                                            widget.bookingRepository
                                                .transitionStatus(
                                              requestId: r.id,
                                              actorUserId: uid,
                                              nextStatus: next,
                                            );
                                            widget.notificationService?.emit(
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
                                          } catch (e) {
                                            _showFeedback(
                                              '$e',
                                              isError: true,
                                            );
                                          }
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
                      'Completed Jobs',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    if (completedJobs.isEmpty)
                      const AppCard(child: Text('No completed jobs yet.'))
                    else
                      ...completedJobs.map(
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
                                const StatusBadge(
                                  label: 'COMPLETED',
                                  tone: StatusTone.success,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppTokens.spaceLg),
                    Text(
                      'Cancelled Jobs',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    if (cancelledJobs.isEmpty)
                      const AppCard(child: Text('No cancelled jobs.'))
                    else
                      ...cancelledJobs.map(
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
                                const StatusBadge(
                                  label: 'CANCELLED',
                                  tone: StatusTone.danger,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
