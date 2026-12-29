import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/providers/provider_dashboard_screen.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
      'unverified provider cannot go online or accept; verified available provider can accept and complete',
      (tester) async {
    final auth = AuthController(repository: LocalAuthRepository());
    await auth.register(
      fullName: 'Pro',
      email: 'pro@example.com',
      password: 'Password123!',
      role: UserRole.provider,
    );
    final providers = ProviderRepository();
    final profile = providers.registerProvider(
      actingUserId: auth.session!.userId,
      businessName: 'QuickFix',
      contactPhone: '9876543210',
      supportedServices: {ServiceCategoryId.flatTyre},
      serviceAreaLabel: 'East',
      coverageRadiusKm: 15,
    );

    // Unverified provider cannot go online in repository.
    expect(
      () => providers.updateOwnProfile(
        actingUserId: auth.session!.userId,
        providerId: profile.id,
        isAvailable: true,
      ),
      throwsStateError,
    );

    final bookings = BookingRepository();
    final req = bookings.createRequest(
      authenticatedDriverId: 'd1',
      driverName: 'Customer One',
      serviceCategory: ServiceCategoryId.flatTyre,
      vehicleLabel: '2020 Swift',
      problemDescription: 'Front left tyre flat.',
      location: const SelectedLocation(label: 'Ring Road', isManual: true),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProviderDashboardScreen(
          authController: auth,
          providerRepository: providers,
          bookingRepository: bookings,
        ),
      ),
    );

    // Unverified: sees Pending verification and cannot accept.
    expect(find.text('Pending verification'), findsOneWidget);
    expect(find.text('Verification required'), findsOneWidget);

    // Admin approves provider, but provider is still offline.
    providers.setVerificationStatus(
      isAdmin: true,
      providerId: profile.id,
      status: ProviderVerificationStatus.verified,
    );
    await tester.pump();
    expect(find.text('Go available to accept'), findsOneWidget);

    // Provider toggles available -> Accept Request enabled.
    providers.updateOwnProfile(
      actingUserId: auth.session!.userId,
      providerId: profile.id,
      isAvailable: true,
    );
    await tester.pump();

    await tester.tap(find.text('Accept Request'));
    await tester.pump();
    expect(
      bookings.getByIdForActor(requestId: req.id, actorUserId: 'd1').status,
      RequestStatus.accepted,
    );

    // Advance to completed and verify it moves to Completed Jobs.
    await tester.ensureVisible(find.text('Mark enRoute'));
    await tester.tap(find.text('Mark enRoute'));
    await tester.pump();
    await tester.ensureVisible(find.text('Mark inProgress'));
    await tester.tap(find.text('Mark inProgress'));
    await tester.pump();
    await tester.ensureVisible(find.text('Mark completed'));
    await tester.tap(find.text('Mark completed'));
    await tester.pump();

    expect(find.text('COMPLETED'), findsOneWidget);
  });
}
