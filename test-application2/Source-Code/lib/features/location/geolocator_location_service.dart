import 'package:geolocator/geolocator.dart';

import 'location_models.dart';

/// Native Android/iOS/Web GPS implementation backed by `geolocator`.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService({
    Future<bool> Function()? isLocationServiceEnabled,
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
    Future<Position> Function()? getCurrentPosition,
  })  : _isServiceEnabled =
            isLocationServiceEnabled ?? Geolocator.isLocationServiceEnabled,
        _checkPermission = checkPermission ?? Geolocator.checkPermission,
        _requestPermission = requestPermission ?? Geolocator.requestPermission,
        _getCurrentPosition = getCurrentPosition ?? _defaultPosition;

  final Future<bool> Function() _isServiceEnabled;
  final Future<LocationPermission> Function() _checkPermission;
  final Future<LocationPermission> Function() _requestPermission;
  final Future<Position> Function() _getCurrentPosition;

  static Future<Position> _defaultPosition() => Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );

  @override
  bool get isMapProviderConfigured => true;

  @override
  Future<LocationResult> requestCurrentLocation() async {
    try {
      final enabled = await _isServiceEnabled();
      if (!enabled) {
        return const LocationResult(
          permissionState: LocationPermissionState.serviceDisabled,
          message:
              'Device GPS/location services are disabled. Turn them on or enter your landmark manually.',
        );
      }

      var permission = await _checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await _requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const LocationResult(
          permissionState: LocationPermissionState.denied,
          message:
              'Location permission denied. Allow location access or enter your landmark manually.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          permissionState: LocationPermissionState.permanentlyDenied,
          message:
              'Location permission permanently denied. Enable it in Android App Settings or enter manually.',
        );
      }

      final pos = await _getCurrentPosition();
      final point = GeoPoint(latitude: pos.latitude, longitude: pos.longitude);
      if (!point.isValid) {
        return const LocationResult(
          permissionState: LocationPermissionState.unavailable,
          message: 'Received invalid GPS coordinates from device.',
        );
      }

      return LocationResult(
        permissionState: LocationPermissionState.granted,
        location: SelectedLocation(
          label:
              'Current GPS (${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)})',
          coordinates: point,
        ),
      );
    } catch (e) {
      return LocationResult(
        permissionState: LocationPermissionState.unavailable,
        message: 'Unable to obtain GPS location: $e',
      );
    }
  }
}
