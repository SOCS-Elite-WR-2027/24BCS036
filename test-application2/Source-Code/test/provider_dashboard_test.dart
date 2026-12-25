import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/providers/provider_dashboard_screen.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('verified provider can accept and advance request status',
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
    providers.setVerificationStatus(
      isAdmin: true,
      providerId: profile.id,
      status: ProviderVerificationStatus.verified,
    );

    final bookings = BookingRepository();
    final req = bookings.createRequest(
      authenticatedDriverId: 'd1',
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

    await tester.tap(find.text('Accept Request'));
    await tester.pump();
    expect(
      bookings.getByIdForActor(requestId: req.id, actorUserId: 'd1').status,
      RequestStatus.accepted,
    );
  });
}
