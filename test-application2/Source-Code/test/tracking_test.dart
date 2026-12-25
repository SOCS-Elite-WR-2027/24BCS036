import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:breakdown_buddy/features/tracking/tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tracking enforces authorization, consent, freshness, and stop policy',
      () {
    var now = DateTime(2026, 12, 25, 12, 0);
    final bookings = BookingRepository(clock: () => now);
    final tracking = TrackingService(clock: () => now);

    final req = bookings.createRequest(
      authenticatedDriverId: 'd1',
      serviceCategory: ServiceCategoryId.mechanic,
      vehicleLabel: '2023 Civic',
      problemDescription: 'Engine warning light on.',
      location: const SelectedLocation(
        label: 'City Center',
        coordinates: GeoPoint(latitude: 12.9716, longitude: 77.5946),
      ),
    );
    final accepted = bookings.acceptRequest(
      requestId: req.id,
      providerId: 'prv_1',
      providerUserId: 'p1',
      isProviderVerified: true,
    );

    // Requires consent.
    expect(
      () => tracking.recordProviderUpdate(
        request: accepted,
        actingProviderUserId: 'p1',
        providerLocation: const GeoPoint(latitude: 12.98, longitude: 77.60),
        providerConsentGranted: false,
      ),
      throwsStateError,
    );

    tracking.recordProviderUpdate(
      request: accepted,
      actingProviderUserId: 'p1',
      providerLocation: const GeoPoint(latitude: 12.98, longitude: 77.60),
      providerConsentGranted: true,
    );

    // Unauthorized driver denied.
    expect(
      () => tracking.readForActor(request: accepted, actorUserId: 'd2'),
      throwsStateError,
    );

    final fresh = tracking.readForActor(request: accepted, actorUserId: 'd1')!;
    expect(fresh.isStale(now: now), isFalse);
    expect(fresh.etaLabel, contains('Approximate ETA'));

    now = now.add(const Duration(minutes: 5));
    expect(fresh.isStale(now: now), isTrue);

    final cancelled = bookings.transitionStatus(
      requestId: req.id,
      actorUserId: 'd1',
      nextStatus: RequestStatus.cancelled,
    );
    expect(
      tracking.readForActor(request: cancelled, actorUserId: 'd1'),
      isNull,
    );
  });
}
