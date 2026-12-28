import 'package:breakdown_buddy/features/driver/driver_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('driver vehicle CRUD and strict ownership enforcement', () {
    final repo = DriverRepository();
    repo.getProfile(
      actingUserId: 'u1',
      fallbackName: 'Driver One',
      fallbackEmail: 'one@example.com',
    );
    repo.updateProfile(
      actingUserId: 'u1',
      targetUserId: 'u1',
      fullName: 'Driver One Updated',
      phone: '+91 9876543210',
    );

    expect(
      () => repo.updateProfile(
        actingUserId: 'u2',
        targetUserId: 'u1',
        fullName: 'Hijacked',
      ),
      throwsA(isA<OwnershipException>()),
    );

    final vehicle = repo.addVehicle(
      actingUserId: 'u1',
      make: 'Toyota',
      model: 'Corolla',
      year: 2022,
      plateNumber: 'ka01ab1234',
      color: 'Silver',
      fuelType: 'Hybrid',
    );
    expect(vehicle.plateNumber, 'KA01AB1234');
    expect(vehicle.fuelType, 'Hybrid');
    expect(vehicle.isDefault, isTrue);

    final second = repo.addVehicle(
      actingUserId: 'u1',
      make: 'Tata',
      model: 'Nexon',
      year: 2024,
      plateNumber: 'ka02cd5678',
      fuelType: 'EV',
    );
    expect(second.isDefault, isFalse);
    repo.setDefaultVehicle(actingUserId: 'u1', vehicleId: second.id);
    expect(
      repo.listVehicles('u1').firstWhere((v) => v.id == second.id).isDefault,
      isTrue,
    );
    expect(repo.listVehicles('u1').length, 2);
    expect(repo.listVehicles('u2'), isEmpty);

    expect(
      () => repo.removeVehicle(actingUserId: 'u2', vehicleId: vehicle.id),
      throwsA(isA<OwnershipException>()),
    );

    repo.removeVehicle(actingUserId: 'u1', vehicleId: vehicle.id);
    repo.removeVehicle(actingUserId: 'u1', vehicleId: second.id);
    expect(repo.listVehicles('u1'), isEmpty);
  });

  test('phone and year validation', () {
    expect(DriverRepository.validatePhone(''), isNull);
    expect(DriverRepository.validatePhone('abc'), isNotNull);
    expect(DriverRepository.validateYear('2024'), isNull);
    expect(DriverRepository.validateYear('1800'), isNotNull);
  });
}
