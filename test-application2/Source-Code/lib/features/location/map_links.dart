import 'map_launcher_stub.dart'
    if (dart.library.js_interop) 'map_launcher_web.dart';
import 'location_models.dart';

/// Builds standard Google Maps URLs from coordinates or a text landmark.
abstract final class MapLinks {
  static Uri googleMapsSearchUri({
    String? query,
    GeoPoint? coordinates,
  }) {
    final target = coordinates != null && coordinates.isValid
        ? '${coordinates.latitude},${coordinates.longitude}'
        : (query ?? '').trim();
    return Uri.https(
      'www.google.com',
      '/maps/search/',
      {
        'api': '1',
        'query': target,
      },
    );
  }

  static Uri googleMapsDirectionsUri({
    required String destinationLabel,
    GeoPoint? coordinates,
  }) {
    final dest = coordinates != null && coordinates.isValid
        ? '${coordinates.latitude},${coordinates.longitude}'
        : destinationLabel.trim();
    return Uri.https(
      'www.google.com',
      '/maps/dir/',
      {
        'api': '1',
        'destination': dest,
      },
    );
  }

  /// Opens [uri] in a new browser tab on Web; returns false if platform
  /// cannot launch directly (caller can fall back to copying the URL).
  static Future<bool> openExternal(Uri uri) => openExternalUrl(uri.toString());
}
