import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/contacts/emergency_contacts.dart';
import 'package:breakdown_buddy/features/driver/driver_models.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:breakdown_buddy/features/tracking/tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('horizontal isolation across vehicles, contacts, requests, and tracking',
      () {
    final drivers = DriverRepository();
    final vehicle = drivers.addVehicle(
      actingUserId: 'driver_a',
      make: 'Hyundai',
      model: 'i20',
      year: 2021,
      plateNumber: 'TN01AB1111',
    );
    expect(
      () => drivers.removeVehicle(
        actingUserId: 'driver_b',
        vehicleId: vehicle.id,
      ),
      throwsA(isA<OwnershipException>()),
    );

    final contacts = EmergencyContactsRepository();
    final contact = contacts.addContact(
      actingUserId: 'driver_a',
      name: 'Sibling',
      phoneNumber: '9876543210',
    );
    expect(
      () => contacts.removeContact(
        actingUserId: 'driver_b',
        contactId: contact.id,
      ),
      throwsA(isA<OwnershipException>()),
    );

    final bookings = BookingRepository();
    final req = bookings.createRequest(
      authenticatedDriverId: 'driver_a',
      serviceCategory: ServiceCategoryId.fuel,
      vehicleLabel: '2021 Hyundai i20',
      problemDescription: 'Out of fuel near exit 4.',
      location: const SelectedLocation(
        label: 'Exit 4',
        coordinates: GeoPoint(latitude: 12.97, longitude: 77.59),
      ),
    );
    expect(
      () => bookings.getByIdForActor(requestId: req.id, actorUserId: 'driver_b'),
      throwsA(isA<BookingException>()),
    );

    final accepted = bookings.acceptRequest(
      requestId: req.id,
      providerId: 'prv_1',
      providerUserId: 'provider_1',
      isProviderVerified: true,
    );
    final tracking = TrackingService();
    tracking.recordProviderUpdate(
      request: accepted,
      actingProviderUserId: 'provider_1',
      providerLocation: const GeoPoint(latitude: 12.98, longitude: 77.60),
      providerConsentGranted: true,
    );
    expect(
      () => tracking.readForActor(request: accepted, actorUserId: 'driver_b'),
      throwsStateError,
    );
  });

  test('vertical privilege escalation blocked', () async {
    final auth = AuthController(repository: LocalAuthRepository());
    final adminAttempt = await auth.register(
      fullName: 'Driver',
      email: 'escalate@example.com',
      password: 'Password123!',
      role: UserRole.admin,
    );
    expect(adminAttempt, isFalse);

    final providers = ProviderRepository();
    final p = providers.registerProvider(
      actingUserId: 'provider_1',
      businessName: 'AutoCare',
      contactPhone: '9876543210',
      supportedServices: {ServiceCategoryId.mechanic},
      serviceAreaLabel: 'South',
      coverageRadiusKm: 10,
    );
    expect(
      () => providers.setVerificationStatus(
        isAdmin: false,
        providerId: p.id,
        status: ProviderVerificationStatus.verified,
      ),
      throwsStateError,
    );
  });
}
