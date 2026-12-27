import 'package:breakdown_buddy/features/location/geolocator_location_service.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  test('GeoPoint validation and Haversine distance', () {
    const a = GeoPoint(latitude: 12.9716, longitude: 77.5946);
    const b = GeoPoint(latitude: 12.9352, longitude: 77.6245);
    expect(a.isValid, isTrue);
    expect(a.distanceKmTo(b), inInclusiveRange(4.0, 6.0));

    expect(GeoPoint.validateLatitude('91'), isNotNull);
    expect(GeoPoint.validateLongitude('-181'), isNotNull);
    expect(GeoPoint.validateLatitude('12.9'), isNull);
  });

  test('UnconfiguredLocationService reports denial and unavailable states honestly',
      () async {
    const denied = UnconfiguredLocationService(
      permissionState: LocationPermissionState.denied,
    );
    final result = await denied.requestCurrentLocation();
    expect(result.permissionState, LocationPermissionState.denied);
    expect(result.location, isNull);
    expect(denied.isMapProviderConfigured, isFalse);
  });

  test('GeolocatorLocationService handles disabled, denied, forever, and granted',
      () async {
    final disabled = GeolocatorLocationService(
      isLocationServiceEnabled: () async => false,
    );
    expect(
      (await disabled.requestCurrentLocation()).permissionState,
      LocationPermissionState.serviceDisabled,
    );

    final deniedForever = GeolocatorLocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.deniedForever,
    );
    expect(
      (await deniedForever.requestCurrentLocation()).permissionState,
      LocationPermissionState.permanentlyDenied,
    );

    final granted = GeolocatorLocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.whileInUse,
      getCurrentPosition: () async => Position(
        longitude: 77.5946,
        latitude: 12.9716,
        timestamp: DateTime(2026, 12, 27),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ),
    );
    final res = await granted.requestCurrentLocation();
    expect(res.permissionState, LocationPermissionState.granted);
    expect(res.location?.coordinates?.latitude, 12.9716);
    expect(res.location?.coordinates?.longitude, 77.5946);
  });
}
