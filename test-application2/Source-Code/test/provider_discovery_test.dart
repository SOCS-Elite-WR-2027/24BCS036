import 'package:breakdown_buddy/core/storage/key_value_storage.dart';
import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('discovery returns only verified available providers within radius', () {
    final repo = ProviderRepository();
    const driverLoc = GeoPoint(latitude: 12.9716, longitude: 77.5946);

    final pending = repo.registerProvider(
      actingUserId: 'p1',
      businessName: 'Pending Tow',
      contactPhone: '1111111111',
      supportedServices: {ServiceCategoryId.towing},
      serviceAreaLabel: 'Central',
      coverageRadiusKm: 20,
      baseLocation: const GeoPoint(latitude: 12.9720, longitude: 77.5950),
    );
    expect(pending.verificationStatus, ProviderVerificationStatus.pending);

    final far = repo.registerProvider(
      actingUserId: 'p2',
      businessName: 'Far Tow',
      contactPhone: '2222222222',
      supportedServices: {ServiceCategoryId.towing},
      serviceAreaLabel: 'Remote',
      coverageRadiusKm: 5,
      baseLocation: const GeoPoint(latitude: 13.5, longitude: 77.5946),
    );
    repo.setVerificationStatus(
      isAdmin: true,
      providerId: far.id,
      status: ProviderVerificationStatus.verified,
    );
    repo.updateOwnProfile(
      actingUserId: 'p2',
      providerId: far.id,
      isAvailable: true,
    );

    final valid = repo.registerProvider(
      actingUserId: 'p3',
      businessName: 'Nearby Verified Tow',
      contactPhone: '3333333333',
      supportedServices: {ServiceCategoryId.towing},
      serviceAreaLabel: 'Central',
      coverageRadiusKm: 15,
      baseLocation: const GeoPoint(latitude: 12.9800, longitude: 77.6000),
    );
    repo.setVerificationStatus(
      isAdmin: true,
      providerId: valid.id,
      status: ProviderVerificationStatus.verified,
    );
    repo.updateOwnProfile(
      actingUserId: 'p3',
      providerId: valid.id,
      isAvailable: true,
    );

    final towMatches = repo.discover(
      serviceCategory: ServiceCategoryId.towing,
      driverLocation: driverLoc,
    );
    expect(towMatches.map((m) => m.provider.id), [valid.id]);

    final fuelMatches = repo.discover(
      serviceCategory: ServiceCategoryId.fuel,
      driverLocation: driverLoc,
    );
    expect(fuelMatches, isEmpty);
  });

  test('non-admin cannot self-verify provider', () {
    final repo = ProviderRepository();
    final p = repo.registerProvider(
      actingUserId: 'p1',
      businessName: 'Self Verify Test',
      contactPhone: '1234567890',
      supportedServices: {ServiceCategoryId.mechanic},
      serviceAreaLabel: 'West',
      coverageRadiusKm: 10,
    );

    expect(
      () => repo.setVerificationStatus(
        isAdmin: false,
        providerId: p.id,
        status: ProviderVerificationStatus.verified,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('verified providers persist and restore across storage restart', () async {
    final storage = MemoryKeyValueStorage();
    final first = ProviderRepository(storage: storage);
    final p = first.registerProvider(
      actingUserId: 'p1',
      businessName: 'Persisted Garage',
      contactPhone: '9876543210',
      supportedServices: {ServiceCategoryId.mechanic},
      serviceAreaLabel: 'Center',
      coverageRadiusKm: 20,
      baseLocation: const GeoPoint(latitude: 12.97, longitude: 77.59),
    );
    first.setVerificationStatus(
      isAdmin: true,
      providerId: p.id,
      status: ProviderVerificationStatus.verified,
    );
    first.updateOwnProfile(
      actingUserId: 'p1',
      providerId: p.id,
      isAvailable: true,
    );

    final restored = ProviderRepository(storage: storage);
    await restored.load();
    final matches = restored.discover(
      serviceCategory: ServiceCategoryId.mechanic,
      driverLocation: const GeoPoint(latitude: 12.971, longitude: 77.591),
    );
    expect(matches.length, 1);
    expect(matches.first.provider.businessName, 'Persisted Garage');
  });
}
