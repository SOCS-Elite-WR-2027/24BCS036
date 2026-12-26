import 'dart:async';
import 'dart:js_interop';

import 'location_models.dart';

@JS('navigator.geolocation')
external _Geolocation? get _geolocation;

extension type _Geolocation(JSObject _) implements JSObject {
  external void getCurrentPosition(
    JSFunction success,
    JSFunction error,
    _PositionOptions options,
  );
}

extension type _PositionOptions._(JSObject _) implements JSObject {
  external factory _PositionOptions({
    bool enableHighAccuracy,
    int timeout,
    int maximumAge,
  });
}

extension type _Position(JSObject _) implements JSObject {
  external _Coords get coords;
}

extension type _Coords(JSObject _) implements JSObject {
  external double get latitude;
  external double get longitude;
}

extension type _PositionError(JSObject _) implements JSObject {
  external int get code;
  external String get message;
}

LocationService createPlatformLocationService() => const _BrowserLocationService();

class _BrowserLocationService implements LocationService {
  const _BrowserLocationService();

  @override
  bool get isMapProviderConfigured => true;

  @override
  Future<LocationResult> requestCurrentLocation() {
    final geo = _geolocation;
    if (geo == null) {
      return Future.value(
        const LocationResult(
          permissionState: LocationPermissionState.unavailable,
          message: 'Browser geolocation is not supported on this device.',
        ),
      );
    }

    final completer = Completer<LocationResult>();
    final onSuccess = ((_Position pos) {
      final point = GeoPoint(
        latitude: pos.coords.latitude,
        longitude: pos.coords.longitude,
      );
      if (!point.isValid) {
        completer.complete(
          const LocationResult(
            permissionState: LocationPermissionState.unavailable,
            message: 'Received invalid coordinates from browser.',
          ),
        );
        return;
      }
      completer.complete(
        LocationResult(
          permissionState: LocationPermissionState.granted,
          location: SelectedLocation(
            label:
                'Current GPS (${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)})',
            coordinates: point,
          ),
        ),
      );
    }).toJS;

    final onError = ((_PositionError err) {
      final state = switch (err.code) {
        1 => LocationPermissionState.denied,
        2 => LocationPermissionState.serviceDisabled,
        _ => LocationPermissionState.unavailable,
      };
      completer.complete(
        LocationResult(
          permissionState: state,
          message: switch (err.code) {
            1 =>
              'Location permission denied in browser. Allow location access or enter manually.',
            2 => 'Location unavailable. Check device GPS/network or enter manually.',
            3 => 'Location request timed out. Try again or enter manually.',
            _ => 'Unable to get location: ${err.message}',
          },
        ),
      );
    }).toJS;

    geo.getCurrentPosition(
      onSuccess,
      onError,
      _PositionOptions(
        enableHighAccuracy: true,
        timeout: 10000,
        maximumAge: 0,
      ),
    );
    return completer.future;
  }
}
