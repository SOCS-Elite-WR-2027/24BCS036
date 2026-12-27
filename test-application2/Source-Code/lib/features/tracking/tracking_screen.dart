import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../booking/booking_models.dart';
import '../location/map_links.dart';
import 'tracking_service.dart';

/// Customer tracking screen showing provider location freshness, ETA,
/// Google Maps link, and automatic stop on completion/cancellation.
class TrackingScreen extends StatelessWidget {
  const TrackingScreen({
    super.key,
    required this.authController,
    required this.bookingRepository,
    required this.trackingService,
    this.requestId,
  });

  final AuthController authController;
  final BookingRepository bookingRepository;
  final TrackingService trackingService;
  final String? requestId;

  @override
  Widget build(BuildContext context) {
    final uid = authController.session!.userId;
    return Scaffold(
      appBar: AppBar(title: const Text('Live Tracking & ETA')),
      body: ListenableBuilder(
        listenable: Listenable.merge([bookingRepository, trackingService]),
        builder: (context, _) {
          final requests = bookingRepository.listForDriver(uid);
          final active = requestId != null
              ? requests.where((r) => r.id == requestId).toList()
              : requests.where((r) => r.isActive).toList();

          if (active.isEmpty) {
            return const EmptyStateView(
              icon: Icons.location_off_outlined,
              title: 'No active request to track',
              message:
                  'Tracking is active only while a verified provider is assigned to an open request.',
            );
          }

          final req = active.first;
          final snap = trackingService.readForActor(
            request: req,
            actorUserId: uid,
          );

          if (snap == null) {
            return EmptyStateView(
              icon: Icons.hourglass_top_outlined,
              title: 'Waiting for provider location',
              message:
                  'Request ${req.id} (${req.status.name}) has no live provider coordinates yet.',
            );
          }

          final stale = snap.isStale();
          return Padding(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            child: AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Request ${req.id}',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      StatusBadge(
                        label: stale ? 'Stale (>2m)' : 'Updated',
                        tone: stale ? StatusTone.warning : StatusTone.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  Text(snap.etaLabel),
                  const SizedBox(height: AppTokens.spaceXs),
                  Text(
                    'Last updated: ${snap.updatedAt.toLocal()}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppButton(
                    label: 'View Provider on Google Maps',
                    icon: Icons.open_in_new,
                    expand: true,
                    onPressed: () => MapLinks.openExternal(
                      MapLinks.googleMapsSearchUri(
                        coordinates: snap.providerLocation,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
