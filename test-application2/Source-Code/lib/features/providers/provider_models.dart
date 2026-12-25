import 'package:flutter/foundation.dart';

import '../location/location_models.dart';
import '../services/service_models.dart';

enum ProviderVerificationStatus { pending, verified, suspended }

class ProviderProfile {
  const ProviderProfile({
    required this.id,
    required this.ownerUserId,
    required this.businessName,
    required this.contactPhone,
    required this.supportedServices,
    required this.serviceAreaLabel,
    required this.coverageRadiusKm,
    this.baseLocation,
    this.isAvailable = false,
    this.verificationStatus = ProviderVerificationStatus.pending,
  });

  final String id;
  final String ownerUserId;
  final String businessName;
  final String contactPhone;
  final Set<ServiceCategoryId> supportedServices;
  final String serviceAreaLabel;
  final double coverageRadiusKm;
  final GeoPoint? baseLocation;
  final bool isAvailable;
  final ProviderVerificationStatus verificationStatus;

  ProviderProfile copyWith({
    String? businessName,
    String? contactPhone,
    Set<ServiceCategoryId>? supportedServices,
    String? serviceAreaLabel,
    double? coverageRadiusKm,
    GeoPoint? baseLocation,
    bool? isAvailable,
    ProviderVerificationStatus? verificationStatus,
  }) {
    return ProviderProfile(
      id: id,
      ownerUserId: ownerUserId,
      businessName: businessName ?? this.businessName,
      contactPhone: contactPhone ?? this.contactPhone,
      supportedServices: supportedServices ?? this.supportedServices,
      serviceAreaLabel: serviceAreaLabel ?? this.serviceAreaLabel,
      coverageRadiusKm: coverageRadiusKm ?? this.coverageRadiusKm,
      baseLocation: baseLocation ?? this.baseLocation,
      isAvailable: isAvailable ?? this.isAvailable,
      verificationStatus: verificationStatus ?? this.verificationStatus,
    );
  }
}

class DiscoveredProvider {
  const DiscoveredProvider({
    required this.provider,
    this.distanceKm,
  });

  final ProviderProfile provider;
  final double? distanceKm;
}

/// Manages provider records and eligible nearby discovery rules.
///
/// Contains zero fabricated/hard-coded providers by default.
class ProviderRepository extends ChangeNotifier {
  final Map<String, ProviderProfile> _providers = {};
  int _nextId = 1;

  List<ProviderProfile> get allProviders =>
      List.unmodifiable(_providers.values);

  ProviderProfile registerProvider({
    required String actingUserId,
    required String businessName,
    required String contactPhone,
    required Set<ServiceCategoryId> supportedServices,
    required String serviceAreaLabel,
    required double coverageRadiusKm,
    GeoPoint? baseLocation,
  }) {
    final id = 'prv_${_nextId++}';
    // Providers ALWAYS start as pending — never self-claimed verified.
    final profile = ProviderProfile(
      id: id,
      ownerUserId: actingUserId,
      businessName: businessName.trim(),
      contactPhone: contactPhone.trim(),
      supportedServices: Set.unmodifiable(supportedServices),
      serviceAreaLabel: serviceAreaLabel.trim(),
      coverageRadiusKm: coverageRadiusKm,
      baseLocation: baseLocation,
      verificationStatus: ProviderVerificationStatus.pending,
    );
    _providers[id] = profile;
    notifyListeners();
    return profile;
  }

  /// Only an administrator may change verification status.
  void setVerificationStatus({
    required bool isAdmin,
    required String providerId,
    required ProviderVerificationStatus status,
  }) {
    if (!isAdmin) {
      throw StateError('Only administrators may change verification status.');
    }
    final existing = _providers[providerId];
    if (existing == null) return;
    _providers[providerId] = existing.copyWith(verificationStatus: status);
    notifyListeners();
  }

  void updateOwnProfile({
    required String actingUserId,
    required String providerId,
    bool? isAvailable,
    String? businessName,
    String? contactPhone,
    Set<ServiceCategoryId>? supportedServices,
    String? serviceAreaLabel,
    double? coverageRadiusKm,
    GeoPoint? baseLocation,
  }) {
    final existing = _providers[providerId];
    if (existing == null || existing.ownerUserId != actingUserId) {
      throw StateError('Access denied: cannot modify another provider profile.');
    }
    _providers[providerId] = existing.copyWith(
      isAvailable: isAvailable,
      businessName: businessName?.trim(),
      contactPhone: contactPhone?.trim(),
      supportedServices: supportedServices != null
          ? Set.unmodifiable(supportedServices)
          : null,
      serviceAreaLabel: serviceAreaLabel?.trim(),
      coverageRadiusKm: coverageRadiusKm,
      baseLocation: baseLocation,
    );
    notifyListeners();
  }

  /// Discovers only verified, available providers matching the category and radius.
  List<DiscoveredProvider> discover({
    required ServiceCategoryId serviceCategory,
    GeoPoint? driverLocation,
    double maxRadiusKm = 50,
  }) {
    final results = <DiscoveredProvider>[];
    for (final p in _providers.values) {
      if (p.verificationStatus != ProviderVerificationStatus.verified) continue;
      if (!p.isAvailable) continue;
      if (!p.supportedServices.contains(serviceCategory)) continue;

      double? distance;
      if (driverLocation != null && p.baseLocation != null) {
        distance = driverLocation.distanceKmTo(p.baseLocation!);
        if (distance > p.coverageRadiusKm || distance > maxRadiusKm) {
          continue;
        }
      }
      results.add(DiscoveredProvider(provider: p, distanceKm: distance));
    }

    results.sort((a, b) {
      if (a.distanceKm == null && b.distanceKm == null) return 0;
      if (a.distanceKm == null) return 1;
      if (b.distanceKm == null) return -1;
      return a.distanceKm!.compareTo(b.distanceKm!);
    });
    return results;
  }
}
