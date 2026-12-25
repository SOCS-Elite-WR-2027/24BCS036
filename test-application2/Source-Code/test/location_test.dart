import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
