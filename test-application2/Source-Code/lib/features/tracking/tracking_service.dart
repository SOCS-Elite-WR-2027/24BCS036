import 'package:flutter/foundation.dart';

import '../booking/booking_models.dart';
import '../location/location_models.dart';

class TrackingSnapshot {
  const TrackingSnapshot({
    required this.requestId,
    required this.providerLocation,
    required this.updatedAt,
    required this.approximateEtaMinutes,
  });

  final String requestId;
  final GeoPoint providerLocation;
  final DateTime updatedAt;
  final int? approximateEtaMinutes;

  bool isStale({DateTime? now, Duration maxAge = const Duration(minutes: 2)}) {
    return (now ?? DateTime.now()).difference(updatedAt) > maxAge;
  }

  String get etaLabel => approximateEtaMinutes == null
      ? 'ETA unavailable — routing service not configured'
      : 'Approximate ETA: ~$approximateEtaMinutes min (straight-line estimate, not live traffic)';
}

/// Manages consent-based location updates only while a request is active.
class TrackingService extends ChangeNotifier {
  TrackingService({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, TrackingSnapshot> _snapshots = {};

  void recordProviderUpdate({
    required AssistanceRequest request,
    required String actingProviderUserId,
    required GeoPoint providerLocation,
    required bool providerConsentGranted,
  }) {
    if (!providerConsentGranted) {
      throw StateError('Provider consent is required to share location.');
    }
    if (request.assignedProviderUserId != actingProviderUserId) {
      throw StateError('Only the assigned provider may publish location.');
    }
    if (!request.isActive || request.status == RequestStatus.pending) {
      stopTracking(request.id);
      throw StateError('Tracking is only allowed during active service.');
    }
    if (!providerLocation.isValid) {
      throw ArgumentError('Invalid provider coordinates.');
    }

    int? etaMinutes;
    final driverCoords = request.location.coordinates;
    if (driverCoords != null) {
      final km = providerLocation.distanceKmTo(driverCoords);
      // Conservative 30 km/h urban approximation, explicitly labeled non-live.
      etaMinutes = ((km / 30.0) * 60.0).ceil().clamp(1, 240);
    }

    _snapshots[request.id] = TrackingSnapshot(
      requestId: request.id,
      providerLocation: providerLocation,
      updatedAt: _clock(),
      approximateEtaMinutes: etaMinutes,
    );
    notifyListeners();
  }

  TrackingSnapshot? readForActor({
    required AssistanceRequest request,
    required String actorUserId,
    bool isAdmin = false,
  }) {
    final authorized = isAdmin ||
        request.driverUserId == actorUserId ||
        request.assignedProviderUserId == actorUserId;
    if (!authorized) {
      throw StateError('Access denied to tracking data.');
    }
    if (request.status == RequestStatus.completed ||
        request.status == RequestStatus.cancelled) {
      stopTracking(request.id);
      return null;
    }
    return _snapshots[request.id];
  }

  void stopTracking(String requestId) {
    if (_snapshots.remove(requestId) != null) {
      notifyListeners();
    }
  }
}
