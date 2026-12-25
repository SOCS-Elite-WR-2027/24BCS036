import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/contacts/emergency_contacts.dart';
import 'package:breakdown_buddy/features/driver/driver_models.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/notifications/notification_service.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/services/pricing_calculator.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:breakdown_buddy/features/tracking/tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('end-to-end driver, provider, tracking, and notification regression flow',
      () async {
    var now = DateTime(2026, 12, 25, 14, 0);
    final auth = AuthController(
      repository: LocalAuthRepository(clock: () => now),
    );
    final drivers = DriverRepository();
    final providers = ProviderRepository();
    final bookings = BookingRepository(clock: () => now);
    final tracking = TrackingService(clock: () => now);
    final contacts = EmergencyContactsRepository();
    final notifications = NotificationService(clock: () => now);

    // 1. Driver registers and adds vehicle + emergency contact.
    expect(
      await auth.register(
        fullName: 'E2E Driver',
        email: 'driver@e2e.example',
        password: 'Password123!',
        role: UserRole.driver,
      ),
      isTrue,
    );
    final driverId = auth.session!.userId;
    final vehicle = drivers.addVehicle(
      actingUserId: driverId,
      make: 'Maruti',
      model: 'Baleno',
      year: 2023,
      plateNumber: 'ka05xy9999',
    );
    contacts.addContact(
      actingUserId: driverId,
      name: 'Family Contact',
      phoneNumber: '+91 9876500000',
    );

    // 2. Pricing estimate for towing.
    final towing = ServiceCatalog.byId(ServiceCategoryId.towing);
    final estimate = PricingCalculator.estimate(category: towing, distanceKm: 12);
    expect(estimate.total, 85.0);

    // 3. Driver creates request.
    final req = bookings.createRequest(
      authenticatedDriverId: driverId,
      serviceCategory: ServiceCategoryId.towing,
      vehicleLabel: vehicle.displayName,
      problemDescription: 'Engine stalled on outer ring road.',
      location: const SelectedLocation(
        label: 'Outer Ring Road',
        coordinates: GeoPoint(latitude: 12.97, longitude: 77.59),
      ),
    );
    notifications.emit(
      recipientUserId: driverId,
      requestId: req.id,
      eventType: NotificationEventType.requestReceived,
    );

    // 4. Provider registers, gets admin-verified, goes available, and accepts.
    final providerAuth = AuthController(
      repository: LocalAuthRepository(clock: () => now),
    );
    expect(
      await providerAuth.register(
        fullName: 'E2E Provider',
        email: 'provider@e2e.example',
        password: 'Password123!',
        role: UserRole.provider,
      ),
      isTrue,
    );
    final providerUserId = providerAuth.session!.userId;
    final providerProfile = providers.registerProvider(
      actingUserId: providerUserId,
      businessName: 'RingRoad Tow',
      contactPhone: '9876511111',
      supportedServices: {ServiceCategoryId.towing},
      serviceAreaLabel: 'Ring Road',
      coverageRadiusKm: 25,
      baseLocation: const GeoPoint(latitude: 12.98, longitude: 77.60),
    );
    providers.setVerificationStatus(
      isAdmin: true,
      providerId: providerProfile.id,
      status: ProviderVerificationStatus.verified,
    );
    providers.updateOwnProfile(
      actingUserId: providerUserId,
      providerId: providerProfile.id,
      isAvailable: true,
    );

    final discovered = providers.discover(
      serviceCategory: ServiceCategoryId.towing,
      driverLocation: req.location.coordinates,
    );
    expect(discovered.length, 1);

    final accepted = bookings.acceptRequest(
      requestId: req.id,
      providerId: providerProfile.id,
      providerUserId: providerUserId,
      isProviderVerified: true,
    );
    notifications.emit(
      recipientUserId: driverId,
      requestId: req.id,
      eventType: NotificationEventType.providerAssigned,
    );

    // 5. Tracking during active request and completion cleanup.
    tracking.recordProviderUpdate(
      request: accepted,
      actingProviderUserId: providerUserId,
      providerLocation: const GeoPoint(latitude: 12.975, longitude: 77.595),
      providerConsentGranted: true,
    );
    expect(
      tracking.readForActor(request: accepted, actorUserId: driverId),
      isNotNull,
    );

    bookings.transitionStatus(
      requestId: req.id,
      actorUserId: providerUserId,
      nextStatus: RequestStatus.enRoute,
    );
    bookings.transitionStatus(
      requestId: req.id,
      actorUserId: providerUserId,
      nextStatus: RequestStatus.inProgress,
    );
    final completed = bookings.transitionStatus(
      requestId: req.id,
      actorUserId: providerUserId,
      nextStatus: RequestStatus.completed,
    );
    notifications.emit(
      recipientUserId: driverId,
      requestId: req.id,
      eventType: NotificationEventType.serviceCompleted,
    );

    expect(
      tracking.readForActor(request: completed, actorUserId: driverId),
      isNull,
    );
    expect(notifications.listForUser(driverId).length, 3);
  });
}
