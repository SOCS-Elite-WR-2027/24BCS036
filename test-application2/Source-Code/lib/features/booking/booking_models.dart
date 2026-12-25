import 'package:flutter/foundation.dart';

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
    required this.serviceCategory,
    required this.vehicleLabel,
    required this.problemDescription,
    required this.location,
    required this.status,
    required this.createdAt,
    required this.history,
    this.assignedProviderId,
    this.assignedProviderUserId,
  });

  final String id;
  final String driverUserId;
  final ServiceCategoryId serviceCategory;
  final String vehicleLabel;
  final String problemDescription;
  final SelectedLocation location;
  final RequestStatus status;
  final DateTime createdAt;
  final List<StatusHistoryEntry> history;
  final String? assignedProviderId;
  final String? assignedProviderUserId;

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
  }) {
    return AssistanceRequest(
      id: id,
      driverUserId: driverUserId,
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
  BookingRepository({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, AssistanceRequest> _requests = {};
  int _nextId = 1;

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
    notifyListeners();
    return req;
  }

  List<AssistanceRequest> listForDriver(String authenticatedDriverId) {
    return _requests.values
        .where((r) => r.driverUserId == authenticatedDriverId)
        .toList(growable: false);
  }

  /// Eligible pending requests for authorized providers (redacts precise coords
  /// in UI until accepted).
  List<AssistanceRequest> listPendingForProviders() {
    return _requests.values
        .where((r) => r.status == RequestStatus.pending)
        .toList(growable: false);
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
    notifyListeners();
    return updated;
  }
}
