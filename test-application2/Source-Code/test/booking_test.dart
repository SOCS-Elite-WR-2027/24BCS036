import 'package:breakdown_buddy/core/storage/key_value_storage.dart';
import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('booking creation, duplicate prevention, and atomic acceptance', () {
    final repo = BookingRepository();
    final req = repo.createRequest(
      authenticatedDriverId: 'd1',
      serviceCategory: ServiceCategoryId.battery,
      vehicleLabel: '2021 Honda Civic',
      problemDescription: 'Car will not start, clicking sound.',
      location: const SelectedLocation(label: 'MG Road', isManual: true),
    );
    expect(req.status, RequestStatus.pending);
    expect(req.assignedProviderId, isNull);

    // Duplicate active request blocked.
    expect(
      () => repo.createRequest(
        authenticatedDriverId: 'd1',
        serviceCategory: ServiceCategoryId.battery,
        vehicleLabel: '2021 Honda Civic',
        problemDescription: 'Duplicate request test',
        location: const SelectedLocation(label: 'MG Road', isManual: true),
      ),
      throwsA(isA<BookingException>()),
    );

    // Ownership enforced.
    expect(
      () => repo.getByIdForActor(requestId: req.id, actorUserId: 'd2'),
      throwsA(isA<BookingException>()),
    );

    // Unverified provider cannot accept.
    expect(
      () => repo.acceptRequest(
        requestId: req.id,
        providerId: 'prv_1',
        providerUserId: 'p1',
        isProviderVerified: false,
      ),
      throwsA(isA<BookingException>()),
    );

    // First verified provider wins.
    final accepted = repo.acceptRequest(
      requestId: req.id,
      providerId: 'prv_1',
      providerUserId: 'p1',
      isProviderVerified: true,
    );
    expect(accepted.status, RequestStatus.accepted);

    // Second provider cannot double-accept.
    expect(
      () => repo.acceptRequest(
        requestId: req.id,
        providerId: 'prv_2',
        providerUserId: 'p2',
        isProviderVerified: true,
      ),
      throwsA(isA<BookingException>()),
    );

    // Invalid jump pending/accepted -> completed blocked.
    expect(
      () => repo.transitionStatus(
        requestId: req.id,
        actorUserId: 'p1',
        nextStatus: RequestStatus.completed,
      ),
      throwsA(isA<BookingException>()),
    );

    // Valid progression.
    repo.transitionStatus(
      requestId: req.id,
      actorUserId: 'p1',
      nextStatus: RequestStatus.enRoute,
    );
    repo.transitionStatus(
      requestId: req.id,
      actorUserId: 'p1',
      nextStatus: RequestStatus.inProgress,
    );
    final done = repo.transitionStatus(
      requestId: req.id,
      actorUserId: 'p1',
      nextStatus: RequestStatus.completed,
    );
    expect(done.status, RequestStatus.completed);
    expect(done.history.length, 5);
  });

  test('requests and status history persist across storage restart', () async {
    final storage = MemoryKeyValueStorage();
    final first = BookingRepository(storage: storage);
    final req = first.createRequest(
      authenticatedDriverId: 'd1',
      serviceCategory: ServiceCategoryId.towing,
      vehicleLabel: '2022 Corolla',
      problemDescription: 'Transmission stuck.',
      location: const SelectedLocation(label: 'Ring Road'),
    );
    first.acceptRequest(
      requestId: req.id,
      providerId: 'prv_1',
      providerUserId: 'p1',
      isProviderVerified: true,
    );

    final restored = BookingRepository(storage: storage);
    await restored.load();
    final loaded = restored.getByIdForActor(requestId: req.id, actorUserId: 'd1');
    expect(loaded.status, RequestStatus.accepted);
    expect(loaded.assignedProviderId, 'prv_1');
    expect(loaded.history.length, 2);
  });

  test('provider rejection hides request from rejecting provider only', () {
    final repo = BookingRepository();
    final req = repo.createRequest(
      authenticatedDriverId: 'd1',
      driverName: 'Alex Driver',
      serviceCategory: ServiceCategoryId.mechanic,
      vehicleLabel: '2021 Swift',
      problemDescription: 'Alternator noise.',
      location: const SelectedLocation(label: 'Highway 4'),
    );

    repo.rejectRequest(
      requestId: req.id,
      providerId: 'prv_1',
      providerUserId: 'p1',
    );
    expect(repo.listPendingForProviders(providerId: 'prv_1'), isEmpty);
    expect(repo.listPendingForProviders(providerId: 'prv_2').length, 1);
  });
}
