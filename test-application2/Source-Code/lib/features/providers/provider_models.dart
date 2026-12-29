import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/storage/key_value_storage.dart';
import '../location/location_models.dart';
import '../services/service_models.dart';

enum ProviderVerificationStatus { pending, verified, rejected, suspended }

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

/// Manages provider records and eligible nearby discovery rules,
/// persisted via [KeyValueStorage].
///
/// Contains zero fabricated/hard-coded providers by default.
class ProviderRepository extends ChangeNotifier {
  ProviderRepository({KeyValueStorage? storage})
      : _storage = storage ?? MemoryKeyValueStorage();

  static const String _storageKey = 'bb_providers_v1';
  final KeyValueStorage _storage;
  final Map<String, ProviderProfile> _providers = {};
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
      final profile = ProviderProfile(
        id: m['id'] as String,
        ownerUserId: m['ownerUserId'] as String,
        businessName: m['businessName'] as String,
        contactPhone: m['contactPhone'] as String,
        supportedServices: (m['services'] as List<dynamic>)
            .map((e) => ServiceCategoryId.values.byName(e as String))
            .toSet(),
        serviceAreaLabel: m['serviceAreaLabel'] as String,
        coverageRadiusKm: (m['coverageRadiusKm'] as num).toDouble(),
        baseLocation: lat != null && lng != null
            ? GeoPoint(latitude: lat, longitude: lng)
            : null,
        isAvailable: m['isAvailable'] as bool? ?? false,
        verificationStatus: ProviderVerificationStatus.values
            .byName(m['verificationStatus'] as String),
      );
      _providers[profile.id] = profile;
      _nextId++;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final encoded = _providers.values
        .map(
          (p) => {
            'id': p.id,
            'ownerUserId': p.ownerUserId,
            'businessName': p.businessName,
            'contactPhone': p.contactPhone,
            'services': p.supportedServices.map((s) => s.name).toList(),
            'serviceAreaLabel': p.serviceAreaLabel,
            'coverageRadiusKm': p.coverageRadiusKm,
            'lat': p.baseLocation?.latitude,
            'lng': p.baseLocation?.longitude,
            'isAvailable': p.isAvailable,
            'verificationStatus': p.verificationStatus.name,
          },
        )
        .toList();
    await _storage.write(_storageKey, jsonEncode(encoded));
  }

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
    _persist();
    notifyListeners();
    return profile;
  }

  /// Reloads provider records from persistent storage (for manual refresh).
  Future<void> refresh() async {
    _loaded = false;
    _providers.clear();
    _nextId = 1;
    await load();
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
    // Force offline if rejected or suspended.
    final forceOffline = status != ProviderVerificationStatus.verified;
    _providers[providerId] = existing.copyWith(
      verificationStatus: status,
      isAvailable: forceOffline ? false : existing.isAvailable,
    );
    _persist();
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
    if (isAvailable == true &&
        existing.verificationStatus != ProviderVerificationStatus.verified) {
      throw StateError(
        'Unverified providers cannot go online until approved by an admin.',
      );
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
    _persist();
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
