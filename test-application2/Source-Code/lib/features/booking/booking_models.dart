import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/storage/key_value_storage.dart';
import '../location/location_models.dart';
import '../services/service_models.dart';

enum RequestStatus {
  pending,
  accepted,
  enRoute,
  inProgress,
  completed,
  cancelled,
}

class StatusHistoryEntry {
  const StatusHistoryEntry({
    required this.status,
    required this.timestamp,
    required this.actorUserId,
    this.note,
  });

  final RequestStatus status;
  final DateTime timestamp;
  final String actorUserId;
  final String? note;
}

class AssistanceRequest {
  const AssistanceRequest({
    required this.id,
    required this.driverUserId,
    this.driverName = '',
    required this.serviceCategory,
    required this.vehicleLabel,
    required this.problemDescription,
    required this.location,
    required this.status,
    required this.createdAt,
    required this.history,
    this.assignedProviderId,
    this.assignedProviderUserId,
    this.rejectedByProviderIds = const {},
  });

  final String id;
  final String driverUserId;
  final String driverName;
  final ServiceCategoryId serviceCategory;
  final String vehicleLabel;
  final String problemDescription;
  final SelectedLocation location;
  final RequestStatus status;
  final DateTime createdAt;
  final List<StatusHistoryEntry> history;
  final String? assignedProviderId;
  final String? assignedProviderUserId;
  final Set<String> rejectedByProviderIds;

  bool get isActive =>
      status == RequestStatus.pending ||
      status == RequestStatus.accepted ||
      status == RequestStatus.enRoute ||
      status == RequestStatus.inProgress;

  AssistanceRequest copyWith({
    RequestStatus? status,
    List<StatusHistoryEntry>? history,
    String? assignedProviderId,
    String? assignedProviderUserId,
    Set<String>? rejectedByProviderIds,
  }) {
    return AssistanceRequest(
      id: id,
      driverUserId: driverUserId,
      driverName: driverName,
      serviceCategory: serviceCategory,
      vehicleLabel: vehicleLabel,
      problemDescription: problemDescription,
      location: location,
      status: status ?? this.status,
      createdAt: createdAt,
      history: history ?? this.history,
      assignedProviderId: assignedProviderId ?? this.assignedProviderId,
      assignedProviderUserId:
          assignedProviderUserId ?? this.assignedProviderUserId,
      rejectedByProviderIds:
          rejectedByProviderIds ?? this.rejectedByProviderIds,
    );
  }
}

class BookingException implements Exception {
  const BookingException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Manages assistance requests, ownership, duplicate prevention, and atomic
/// provider assignment transitions.
class BookingRepository extends ChangeNotifier {
  BookingRepository({
    DateTime Function()? clock,
    KeyValueStorage? storage,
  })  : _clock = clock ?? DateTime.now,
        _storage = storage ?? MemoryKeyValueStorage();

  static const String _storageKey = 'bb_requests_v1';
  final DateTime Function() _clock;
  final KeyValueStorage _storage;
  final Map<String, AssistanceRequest> _requests = {};
  int _nextId = 1;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _storage.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    final list = jsonDecode(raw) as List<dynamic>;
    for (final item in list) {
      final m = item as Map<String, dynamic>;
      final lat = m['lat'] as double?;
      final lng = m['lng'] as double?;
      final history = (m['history'] as List<dynamic>)
          .map(
            (h) => StatusHistoryEntry(
              status: RequestStatus.values.byName(h['status'] as String),
              timestamp: DateTime.parse(h['timestamp'] as String),
              actorUserId: h['actorUserId'] as String,
              note: h['note'] as String?,
            ),
          )
          .toList();
      final req = AssistanceRequest(
        id: m['id'] as String,
        driverUserId: m['driverUserId'] as String,
        driverName: (m['driverName'] as String?) ?? '',
        serviceCategory:
            ServiceCategoryId.values.byName(m['serviceCategory'] as String),
        vehicleLabel: m['vehicleLabel'] as String,
        problemDescription: m['problemDescription'] as String,
        location: SelectedLocation(
          label: m['locationLabel'] as String,
          coordinates: lat != null && lng != null
              ? GeoPoint(latitude: lat, longitude: lng)
              : null,
          isManual: m['isManual'] as bool? ?? true,
        ),
        status: RequestStatus.values.byName(m['status'] as String),
        createdAt: DateTime.parse(m['createdAt'] as String),
        history: history,
        assignedProviderId: m['assignedProviderId'] as String?,
        assignedProviderUserId: m['assignedProviderUserId'] as String?,
        rejectedByProviderIds:
            ((m['rejectedByProviderIds'] as List<dynamic>?) ?? const [])
                .cast<String>()
                .toSet(),
      );
      _requests[req.id] = req;
      _nextId++;
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    _loaded = false;
    _requests.clear();
    _nextId = 1;
    await load();
  }

  Future<void> _persist() async {
    final encoded = _requests.values
        .map(
          (r) => {
            'id': r.id,
            'driverUserId': r.driverUserId,
            'driverName': r.driverName,
            'serviceCategory': r.serviceCategory.name,
            'vehicleLabel': r.vehicleLabel,
            'problemDescription': r.problemDescription,
            'locationLabel': r.location.label,
            'lat': r.location.coordinates?.latitude,
            'lng': r.location.coordinates?.longitude,
            'isManual': r.location.isManual,
            'status': r.status.name,
            'createdAt': r.createdAt.toIso8601String(),
            'assignedProviderId': r.assignedProviderId,
            'assignedProviderUserId': r.assignedProviderUserId,
            'rejectedByProviderIds': r.rejectedByProviderIds.toList(),
            'history': r.history
                .map(
                  (h) => {
                    'status': h.status.name,
                    'timestamp': h.timestamp.toIso8601String(),
                    'actorUserId': h.actorUserId,
                    'note': h.note,
                  },
                )
                .toList(),
          },
        )
        .toList();
    await _storage.write(_storageKey, jsonEncode(encoded));
  }

  static const Map<RequestStatus, Set<RequestStatus>> _allowedTransitions = {
    RequestStatus.pending: {RequestStatus.accepted, RequestStatus.cancelled},
    RequestStatus.accepted: {RequestStatus.enRoute, RequestStatus.cancelled},
    RequestStatus.enRoute: {RequestStatus.inProgress, RequestStatus.cancelled},
    RequestStatus.inProgress: {RequestStatus.completed, RequestStatus.cancelled},
    RequestStatus.completed: {},
    RequestStatus.cancelled: {},
  };

  static bool canTransition(RequestStatus from, RequestStatus to) =>
      _allowedTransitions[from]?.contains(to) ?? false;

  AssistanceRequest createRequest({
    required String authenticatedDriverId,
    String driverName = '',
    required ServiceCategoryId serviceCategory,
    required String vehicleLabel,
    required String problemDescription,
    required SelectedLocation location,
  }) {
    final description = problemDescription.trim();
    if (description.length < 5) {
      throw const BookingException(
        'Please describe the issue in at least 5 characters.',
      );
    }

    // Prevent accidental duplicate active request for the same category.
    final duplicate = _requests.values.any(
      (r) =>
          r.driverUserId == authenticatedDriverId &&
          r.serviceCategory == serviceCategory &&
          r.isActive,
    );
    if (duplicate) {
      throw const BookingException(
        'You already have an active request for this service category.',
      );
    }

    final now = _clock();
    final id = 'req_${_nextId++}';
    final req = AssistanceRequest(
      id: id,
      driverUserId: authenticatedDriverId,
      driverName: driverName.trim(),
      serviceCategory: serviceCategory,
      vehicleLabel: vehicleLabel.trim(),
      problemDescription: description,
      location: location,
      status: RequestStatus.pending,
      createdAt: now,
      history: [
        StatusHistoryEntry(
          status: RequestStatus.pending,
          timestamp: now,
          actorUserId: authenticatedDriverId,
          note: 'Request submitted — waiting for a provider.',
        ),
      ],
    );
    _requests[id] = req;
    _persist();
    notifyListeners();
    return req;
  }

  List<AssistanceRequest> listForDriver(String authenticatedDriverId) {
    return _requests.values
        .where((r) => r.driverUserId == authenticatedDriverId)
        .toList(growable: false);
  }

  List<AssistanceRequest> get allRequests =>
      List.unmodifiable(_requests.values);

  /// Eligible pending requests for authorized providers (excludes requests
  /// already rejected by [providerId]).
  List<AssistanceRequest> listPendingForProviders({String? providerId}) {
    return _requests.values
        .where(
          (r) =>
              r.status == RequestStatus.pending &&
              (providerId == null ||
                  !r.rejectedByProviderIds.contains(providerId)),
        )
        .toList(growable: false);
  }

  /// Records a provider rejection without cancelling the request for others.
  AssistanceRequest rejectRequest({
    required String requestId,
    required String providerId,
    required String providerUserId,
  }) {
    final req = _requests[requestId];
    if (req == null) throw const BookingException('Request not found.');
    if (req.status != RequestStatus.pending) {
      throw const BookingException('Only pending requests can be rejected.');
    }
    final updated = req.copyWith(
      rejectedByProviderIds: {...req.rejectedByProviderIds, providerId},
      history: [
        ...req.history,
        StatusHistoryEntry(
          status: RequestStatus.pending,
          timestamp: _clock(),
          actorUserId: providerUserId,
          note: 'Declined by provider $providerId.',
        ),
      ],
    );
    _requests[requestId] = updated;
    _persist();
    notifyListeners();
    return updated;
  }

  List<AssistanceRequest> listAssignedToProvider(String providerUserId) {
    return _requests.values
        .where((r) => r.assignedProviderUserId == providerUserId)
        .toList(growable: false);
  }

  AssistanceRequest getByIdForActor({
    required String requestId,
    required String actorUserId,
    bool isAdmin = false,
  }) {
    final req = _requests[requestId];
    if (req == null) throw const BookingException('Request not found.');
    final allowed = isAdmin ||
        req.driverUserId == actorUserId ||
        req.assignedProviderUserId == actorUserId;
    if (!allowed) {
      throw const BookingException('Access denied to this request.');
    }
    return req;
  }

  /// Atomic single-winner acceptance to prevent double-assignment races.
  AssistanceRequest acceptRequest({
    required String requestId,
    required String providerId,
    required String providerUserId,
    required bool isProviderVerified,
  }) {
    if (!isProviderVerified) {
      throw const BookingException(
        'Only verified providers may accept assistance requests.',
      );
    }
    final req = _requests[requestId];
    if (req == null) throw const BookingException('Request not found.');
    if (req.status != RequestStatus.pending || req.assignedProviderId != null) {
      throw const BookingException(
        'Request is no longer available for acceptance.',
      );
    }
    final updated = req.copyWith(
      status: RequestStatus.accepted,
      assignedProviderId: providerId,
      assignedProviderUserId: providerUserId,
      history: [
        ...req.history,
        StatusHistoryEntry(
          status: RequestStatus.accepted,
          timestamp: _clock(),
          actorUserId: providerUserId,
          note: 'Accepted by assigned provider.',
        ),
      ],
    );
    _requests[requestId] = updated;
    _persist();
    notifyListeners();
    return updated;
  }

  AssistanceRequest transitionStatus({
    required String requestId,
    required String actorUserId,
    required RequestStatus nextStatus,
    bool isAdmin = false,
  }) {
    final req = getByIdForActor(
      requestId: requestId,
      actorUserId: actorUserId,
      isAdmin: isAdmin,
    );
    if (!canTransition(req.status, nextStatus)) {
      throw BookingException(
        'Invalid status transition from ${req.status.name} to ${nextStatus.name}.',
      );
    }
    if (nextStatus != RequestStatus.cancelled &&
        actorUserId != req.assignedProviderUserId &&
        !isAdmin) {
      throw const BookingException(
        'Only the assigned provider may advance service progress.',
      );
    }
    final updated = req.copyWith(
      status: nextStatus,
      history: [
        ...req.history,
        StatusHistoryEntry(
          status: nextStatus,
          timestamp: _clock(),
          actorUserId: actorUserId,
        ),
      ],
    );
    _requests[requestId] = updated;
    _persist();
    notifyListeners();
    return updated;
  }
}
