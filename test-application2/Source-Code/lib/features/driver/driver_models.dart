import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/storage/key_value_storage.dart';

class DriverProfile {
  const DriverProfile({
    required this.userId,
    required this.fullName,
    required this.email,
    this.phone = '',
  });

  final String userId;
  final String fullName;
  final String email;
  final String phone;

  DriverProfile copyWith({String? fullName, String? phone}) {
    return DriverProfile(
      userId: userId,
      fullName: fullName ?? this.fullName,
      email: email,
      phone: phone ?? this.phone,
    );
  }
}

class Vehicle {
  const Vehicle({
    required this.id,
    required this.ownerUserId,
    required this.make,
    required this.model,
    required this.year,
    required this.plateNumber,
    this.color = '',
    this.fuelType = 'Petrol',
    this.isDefault = false,
  });

  final String id;
  final String ownerUserId;
  final String make;
  final String model;
  final int year;
  final String plateNumber;
  final String color;
  final String fuelType;
  final bool isDefault;

  Vehicle copyWith({
    String? make,
    String? model,
    int? year,
    String? plateNumber,
    String? color,
    String? fuelType,
    bool? isDefault,
  }) {
    return Vehicle(
      id: id,
      ownerUserId: ownerUserId,
      make: make ?? this.make,
      model: model ?? this.model,
      year: year ?? this.year,
      plateNumber: plateNumber ?? this.plateNumber,
      color: color ?? this.color,
      fuelType: fuelType ?? this.fuelType,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  String get displayName => '$year $make $model';
}

class OwnershipException implements Exception {
  const OwnershipException([this.message = 'Access denied to this record.']);
  final String message;
  @override
  String toString() => message;
}

/// Manages driver profile and vehicle records with strict ownership checks,
/// persisted via [KeyValueStorage].
class DriverRepository extends ChangeNotifier {
  DriverRepository({KeyValueStorage? storage})
      : _storage = storage ?? MemoryKeyValueStorage();

  static const String _storageKey = 'bb_driver_data_v1';
  final KeyValueStorage _storage;
  final Map<String, DriverProfile> _profiles = {};
  final Map<String, Vehicle> _vehicles = {};
  int _nextVehicleId = 1;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _storage.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final profList = (decoded['profiles'] as List<dynamic>?) ?? const [];
    for (final item in profList) {
      final m = item as Map<String, dynamic>;
      final p = DriverProfile(
        userId: m['userId'] as String,
        fullName: m['fullName'] as String,
        email: m['email'] as String,
        phone: (m['phone'] as String?) ?? '',
      );
      _profiles[p.userId] = p;
    }
    final vehList = (decoded['vehicles'] as List<dynamic>?) ?? const [];
    for (final item in vehList) {
      final m = item as Map<String, dynamic>;
      final v = Vehicle(
        id: m['id'] as String,
        ownerUserId: m['ownerUserId'] as String,
        make: m['make'] as String,
        model: m['model'] as String,
        year: m['year'] as int,
        plateNumber: m['plateNumber'] as String,
        color: (m['color'] as String?) ?? '',
        fuelType: (m['fuelType'] as String?) ?? 'Petrol',
        isDefault: (m['isDefault'] as bool?) ?? false,
      );
      _vehicles[v.id] = v;
      _nextVehicleId++;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.write(
      _storageKey,
      jsonEncode({
        'profiles': _profiles.values
            .map(
              (p) => {
                'userId': p.userId,
                'fullName': p.fullName,
                'email': p.email,
                'phone': p.phone,
              },
            )
            .toList(),
        'vehicles': _vehicles.values
            .map(
              (v) => {
                'id': v.id,
                'ownerUserId': v.ownerUserId,
                'make': v.make,
                'model': v.model,
                'year': v.year,
                'plateNumber': v.plateNumber,
                'color': v.color,
                'fuelType': v.fuelType,
                'isDefault': v.isDefault,
              },
            )
            .toList(),
      }),
    );
  }

  DriverProfile getProfile({
    required String actingUserId,
    required String fallbackName,
    required String fallbackEmail,
  }) {
    return _profiles.putIfAbsent(
      actingUserId,
      () => DriverProfile(
        userId: actingUserId,
        fullName: fallbackName,
        email: fallbackEmail,
      ),
    );
  }

  void updateProfile({
    required String actingUserId,
    required String targetUserId,
    required String fullName,
    String? phone,
  }) {
    if (actingUserId != targetUserId) {
      throw const OwnershipException('Cannot modify another user profile.');
    }
    final existing = _profiles[targetUserId];
    if (existing == null) {
      throw const OwnershipException('Profile not found.');
    }
    _profiles[targetUserId] = existing.copyWith(
      fullName: fullName.trim(),
      phone: phone?.trim() ?? existing.phone,
    );
    _persist();
    notifyListeners();
  }

  List<Vehicle> listVehicles(String actingUserId) {
    return _vehicles.values
        .where((v) => v.ownerUserId == actingUserId)
        .toList(growable: false);
  }

  Vehicle addVehicle({
    required String actingUserId,
    required String make,
    required String model,
    required int year,
    required String plateNumber,
    String color = '',
    String fuelType = 'Petrol',
  }) {
    final id = 'veh_${_nextVehicleId++}';
    final isFirst = listVehicles(actingUserId).isEmpty;
    final vehicle = Vehicle(
      id: id,
      ownerUserId: actingUserId,
      make: make.trim(),
      model: model.trim(),
      year: year,
      plateNumber: plateNumber.trim().toUpperCase(),
      color: color.trim(),
      fuelType: fuelType.trim().isEmpty ? 'Petrol' : fuelType.trim(),
      isDefault: isFirst,
    );
    _vehicles[id] = vehicle;
    _persist();
    notifyListeners();
    return vehicle;
  }

  void setDefaultVehicle({
    required String actingUserId,
    required String vehicleId,
  }) {
    final target = _vehicles[vehicleId];
    if (target == null || target.ownerUserId != actingUserId) {
      throw const OwnershipException('Cannot modify another user vehicle.');
    }
    for (final entry in _vehicles.entries.toList()) {
      if (entry.value.ownerUserId == actingUserId) {
        _vehicles[entry.key] =
            entry.value.copyWith(isDefault: entry.key == vehicleId);
      }
    }
    _persist();
    notifyListeners();
  }

  void updateVehicle({
    required String actingUserId,
    required Vehicle updated,
  }) {
    final existing = _vehicles[updated.id];
    if (existing == null || existing.ownerUserId != actingUserId) {
      throw const OwnershipException('Cannot modify another user vehicle.');
    }
    _vehicles[updated.id] = updated.copyWith(
      plateNumber: updated.plateNumber.trim().toUpperCase(),
    );
    _persist();
    notifyListeners();
  }

  void removeVehicle({
    required String actingUserId,
    required String vehicleId,
  }) {
    final existing = _vehicles[vehicleId];
    if (existing == null || existing.ownerUserId != actingUserId) {
      throw const OwnershipException('Cannot remove another user vehicle.');
    }
    _vehicles.remove(vehicleId);
    _persist();
    notifyListeners();
  }

  static String? validatePhone(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null; // optional field
    if (!RegExp(r'^[+0-9()\-\s]{7,20}$').hasMatch(trimmed)) {
      return 'Enter a valid phone number.';
    }
    return null;
  }

  static String? validateYear(String? value) {
    final year = int.tryParse((value ?? '').trim());
    final maxYear = DateTime.now().year + 1;
    if (year == null || year < 1950 || year > maxYear) {
      return 'Enter a year between 1950 and $maxYear.';
    }
    return null;
  }
}
