import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/booking/booking_screens.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/location/map_links.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/safety/sos_toolkit_screen.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('MapLinks builds valid Google Maps search and directions URLs', () {
    final search = MapLinks.googleMapsSearchUri(
      coordinates: const GeoPoint(latitude: 12.9716, longitude: 77.5946),
    );
    expect(search.host, 'www.google.com');
    expect(search.path, '/maps/search/');
    expect(search.queryParameters['query'], '12.9716,77.5946');

    final dirs = MapLinks.googleMapsDirectionsUri(
      destinationLabel: 'MG Road',
    );
    expect(dirs.path, '/maps/dir/');
    expect(dirs.queryParameters['destination'], 'MG Road');
  });

  test('MapLinks opens Google Maps URLs in an external mobile app', () async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    MethodCall? launchCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          launchCall = call;
          return true;
        });

    final uri = MapLinks.googleMapsSearchUri(
      coordinates: const GeoPoint(latitude: 12.9716, longitude: 77.5946),
    );
    late bool opened;
    try {
      opened = await MapLinks.openExternal(uri);
    } finally {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    }

    expect(opened, isTrue);
    expect(launchCall?.method, 'launch');
    expect(launchCall?.arguments['url'], uri.toString());
    expect(launchCall?.arguments['useWebView'], isFalse);
  });

  testWidgets('SosToolkitScreen builds SOS message with Google Maps link',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SosToolkitScreen(
          driverName: 'Alex',
          selectedLocation: SelectedLocation(
            label: 'Outer Ring Road',
            coordinates: GeoPoint(latitude: 12.97, longitude: 77.59),
          ),
        ),
      ),
    );

    expect(find.text('Roadside Safety Checklist'), findsOneWidget);
    expect(find.textContaining('https://www.google.com/maps/search/'), findsOneWidget);

    await tester.tap(find.text('Hazard warning lights turned ON'));
    await tester.pump();
    expect(find.text('1/4 done'), findsOneWidget);
  });

  testWidgets('BookingScreen shows who will receive the request',
      (tester) async {
    final auth = AuthController(repository: LocalAuthRepository());
    await auth.register(
      fullName: 'Driver One',
      email: 'd1@example.com',
      password: 'Password123!',
      role: UserRole.driver,
    );
    final providers = ProviderRepository();
    final prv = providers.registerProvider(
      actingUserId: 'p1',
      businessName: 'Metro Mechanic',
      contactPhone: '9876543210',
      supportedServices: {ServiceCategoryId.mechanic},
      serviceAreaLabel: 'Central',
      coverageRadiusKm: 20,
      baseLocation: const GeoPoint(latitude: 12.972, longitude: 77.595),
    );
    providers.setVerificationStatus(
      isAdmin: true,
      providerId: prv.id,
      status: ProviderVerificationStatus.verified,
    );
    providers.updateOwnProfile(
      actingUserId: 'p1',
      providerId: prv.id,
      isAvailable: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BookingScreen(
          authController: auth,
          bookingRepository: BookingRepository(),
          providerRepository: providers,
          initialCategory: ServiceCategoryId.mechanic,
          initialLocation: const SelectedLocation(
            label: 'MG Road',
            coordinates: GeoPoint(latitude: 12.9716, longitude: 77.5946),
          ),
        ),
      ),
    );

    expect(find.text('Who will receive this request'), findsOneWidget);
    expect(find.textContaining('Metro Mechanic'), findsOneWidget);
  });
}
