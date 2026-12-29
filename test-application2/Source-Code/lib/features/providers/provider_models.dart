import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/network/api_client.dart';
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
    this.ownerName,
    this.ownerEmail,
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
  final String? ownerName;
  final String? ownerEmail;
  final GeoPoint? baseLocation;
  final bool isAvailable;
  final ProviderVerificationStatus verificationStatus;

  ProviderProfile copyWith({
    String? businessName,
    String? contactPhone,
    Set<ServiceCategoryId>? supportedServices,
    String? serviceAreaLabel,
    double? coverageRadiusKm,
    String? ownerName,
    String? ownerEmail,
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
      ownerName: ownerName ?? this.ownerName,
      ownerEmail: ownerEmail ?? this.ownerEmail,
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
  ProviderRepository({
    KeyValueStorage? storage,
    this.apiClient,
    this.tokenProvider,
    this.roleProvider,
  }) : _storage = storage ?? MemoryKeyValueStorage();

  static const String _storageKey = 'bb_providers_v1';
  final KeyValueStorage _storage;
  HttpApiClient? apiClient;
  final String? Function()? tokenProvider;
  final UserRole? Function()? roleProvider;

  void setApiClient(HttpApiClient? next) {
    apiClient = next;
    notifyListeners();
  }
  final Map<String, ProviderProfile> _providers = {};
  int _nextId = 1;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    if (await _syncFromBackend()) {
      return;
    }
    final raw = await _storage.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    final list = jsonDecode(raw) as List<dynamic>;
    for (final item in list) {
      final profile = _profileFromMap(item as Map<String, dynamic>);
      _providers[profile.id] = profile;
      _nextId++;
    }
    notifyListeners();
  }

  ProviderProfile _profileFromMap(Map<String, dynamic> m) {
    final lat = (m['lat'] as num?)?.toDouble();
    final lng = (m['lng'] as num?)?.toDouble();
    return ProviderProfile(
      id: m['id'] as String,
      ownerUserId: m['ownerUserId'] as String,
      businessName: m['businessName'] as String,
      contactPhone: m['contactPhone'] as String,
      supportedServices: (m['services'] as List<dynamic>)
          .map((e) => ServiceCategoryId.values.byName(e as String))
          .toSet(),
      serviceAreaLabel: m['serviceAreaLabel'] as String,
      coverageRadiusKm: (m['coverageRadiusKm'] as num).toDouble(),
      ownerName: m['ownerName'] as String?,
      ownerEmail: m['ownerEmail'] as String?,
      baseLocation: lat != null && lng != null
          ? GeoPoint(latitude: lat, longitude: lng)
          : null,
      isAvailable: m['isAvailable'] as bool? ?? false,
      verificationStatus: ProviderVerificationStatus.values
          .byName(m['verificationStatus'] as String),
    );
  }

  Future<bool> _syncFromBackend() async {
    final client = apiClient;
    final token = tokenProvider?.call();
    if (client == null || token == null || token.isEmpty) return false;
    final role = roleProvider?.call();
    final path =
        role == UserRole.admin ? '/api/admin/providers' : '/api/providers';
    final res = await client.getJson(path, bearerToken: token);
    if (!res.isOk || res.data == null) return false;

    final list = res.data!['providers'] as List<dynamic>? ?? const [];
    _providers.clear();
    _nextId = 1;
    for (final item in list) {
      final profile = _profileFromMap(item as Map<String, dynamic>);
      _providers[profile.id] = profile;
      _nextId++;
    }
    await _persist();
    notifyListeners();
    return true;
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

  bool get hasRemoteApi => apiClient != null;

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
    _pushCreateToBackend(profile);
    return profile;
  }

  Future<void> _pushCreateToBackend(ProviderProfile localProfile) async {
    final client = apiClient;
    final token = tokenProvider?.call();
    if (client == null || token == null || token.isEmpty) return;
    final res = await client.postJson(
      '/api/providers',
      bearerToken: token,
      body: {
        'businessName': localProfile.businessName,
        'contactPhone': localProfile.contactPhone,
        'services': localProfile.supportedServices.map((s) => s.name).toList(),
        'serviceAreaLabel': localProfile.serviceAreaLabel,
        'coverageRadiusKm': localProfile.coverageRadiusKm,
        'lat': localProfile.baseLocation?.latitude,
        'lng': localProfile.baseLocation?.longitude,
      },
    );
    if (res.isOk && res.data != null && res.data!['provider'] != null) {
      final serverProfile =
          _profileFromMap(res.data!['provider'] as Map<String, dynamic>);
      _providers.remove(localProfile.id);
      _providers[serverProfile.id] = serverProfile;
      await _persist();
      notifyListeners();
    }
  }

  /// Reloads provider records from persistent storage / backend (for manual refresh).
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

  /// Updates verification status on the backend (when configured) and locally.
  Future<void> setVerificationStatusRemote({
    required bool isAdmin,
    required String providerId,
    required ProviderVerificationStatus status,
  }) async {
    if (!isAdmin) {
      throw StateError('Only administrators may change verification status.');
    }
    final client = apiClient;
    final token = tokenProvider?.call();
    if (client != null && token != null && token.isNotEmpty) {
      final res = await client.patchJson(
        '/api/admin/providers/$providerId/verification',
        bearerToken: token,
        body: {'verificationStatus': status.name},
      );
      if (!res.isOk) {
        throw StateError(
          res.error?.message ?? 'Failed to update provider verification.',
        );
      }
      if (res.data != null && res.data!['provider'] != null) {
        final updated =
            _profileFromMap(res.data!['provider'] as Map<String, dynamic>);
        _providers[updated.id] = updated;
        await _persist();
        notifyListeners();
        return;
      }
    }
    setVerificationStatus(
      isAdmin: isAdmin,
      providerId: providerId,
      status: status,
    );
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
    _pushUpdateToBackend(_providers[providerId]!);
  }

  Future<void> _pushUpdateToBackend(ProviderProfile profile) async {
    final client = apiClient;
    final token = tokenProvider?.call();
    if (client == null || token == null || token.isEmpty) return;
    await client.patchJson(
      '/api/providers/${profile.id}',
      bearerToken: token,
      body: {
        'isAvailable': profile.isAvailable,
        'businessName': profile.businessName,
        'contactPhone': profile.contactPhone,
        'services': profile.supportedServices.map((s) => s.name).toList(),
        'serviceAreaLabel': profile.serviceAreaLabel,
        'coverageRadiusKm': profile.coverageRadiusKm,
        'lat': profile.baseLocation?.latitude,
        'lng': profile.baseLocation?.longitude,
      },
    );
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
