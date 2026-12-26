import 'dart:math' as math;

import 'browser_location_stub.dart'
    if (dart.library.js_interop) 'browser_location_web.dart';

enum LocationPermissionState {
  notRequested,
  granted,
  denied,
  permanentlyDenied,
  serviceDisabled,
  unavailable,
}

/// Validated geographic coordinate pair. Avoid printing raw coordinates to logs.
class GeoPoint {
  const GeoPoint({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  /// Great-circle distance in kilometers (Haversine formula).
  double distanceKmTo(GeoPoint other) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(other.latitude - latitude);
    final dLon = _degToRad(other.longitude - longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(latitude)) *
            math.cos(_degToRad(other.latitude)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);

  static String? validateLatitude(String? value) {
    final parsed = double.tryParse((value ?? '').trim());
    if (parsed == null || !parsed.isFinite || parsed < -90 || parsed > 90) {
      return 'Latitude must be between -90 and 90.';
    }
    return null;
  }

  static String? validateLongitude(String? value) {
    final parsed = double.tryParse((value ?? '').trim());
    if (parsed == null || !parsed.isFinite || parsed < -180 || parsed > 180) {
      return 'Longitude must be between -180 and 180.';
    }
    return null;
  }
}

class SelectedLocation {
  const SelectedLocation({
    required this.label,
    this.coordinates,
    this.isManual = false,
  });

  final String label;
  final GeoPoint? coordinates;
  final bool isManual;
}

class LocationResult {
  const LocationResult({
    required this.permissionState,
    this.location,
    this.message,
  });

  final LocationPermissionState permissionState;
  final SelectedLocation? location;
  final String? message;
}

/// Abstract location provider so GPS plugins can be plugged in safely.
abstract class LocationService {
  Future<LocationResult> requestCurrentLocation();
  bool get isMapProviderConfigured;

  factory LocationService.platform() => createPlatformLocationService();
}

/// Honest fallback used when no native GPS/map provider is configured.
class UnconfiguredLocationService implements LocationService {
  const UnconfiguredLocationService({
    this.permissionState = LocationPermissionState.unavailable,
  });

  final LocationPermissionState permissionState;

  @override
  bool get isMapProviderConfigured => false;

  @override
  Future<LocationResult> requestCurrentLocation() async {
    return LocationResult(
      permissionState: permissionState,
      message: switch (permissionState) {
        LocationPermissionState.denied =>
          'Location permission denied. Enter your landmark or address manually.',
        LocationPermissionState.permanentlyDenied =>
          'Location permission permanently denied. Enable it in Settings or enter manually.',
        LocationPermissionState.serviceDisabled =>
          'Device location services are disabled. Turn them on or enter manually.',
        _ =>
          'Device GPS plugin is not configured in this build. Use manual location entry.',
      },
    );
  }
}
