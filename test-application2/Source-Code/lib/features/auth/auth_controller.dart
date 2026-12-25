import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/storage/key_value_storage.dart';
import 'auth_models.dart';

/// Local auth repository with optional [KeyValueStorage] persistence so
/// created accounts and active sessions survive browser refresh.
///
/// NOTE: Does NOT silently sign in on failure and does NOT store raw plaintext
/// passwords in its record map. Replace with a real server-backed
/// [AuthRepository] once a backend endpoint is configured in `.env`.
class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository({
    this.sessionDuration = const Duration(hours: 8),
    DateTime Function()? clock,
    KeyValueStorage? storage,
  })  : _clock = clock ?? DateTime.now,
        _storage = storage ?? MemoryKeyValueStorage();

  static const String _accountsKey = 'bb_local_accounts_v1';
  static const String _sessionKey = 'bb_local_session_v1';

  final Duration sessionDuration;
  final DateTime Function() _clock;
  final KeyValueStorage _storage;
  final Map<String, _StoredAccount> _accounts = {};
  AuthSession? _currentSession;
  int _counter = 0;
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final rawAccounts = await _storage.read(_accountsKey);
    if (rawAccounts != null && rawAccounts.isNotEmpty) {
      final decoded = jsonDecode(rawAccounts) as Map<String, dynamic>;
      for (final entry in decoded.entries) {
        final m = entry.value as Map<String, dynamic>;
        _accounts[entry.key] = _StoredAccount(
          userId: m['userId'] as String,
          fullName: m['fullName'] as String,
          salt: m['salt'] as String,
          passwordDigest: m['passwordDigest'] as String,
          role: UserRole.values.byName(m['role'] as String),
        );
        _counter++;
      }
    }

    final rawSession = await _storage.read(_sessionKey);
    if (rawSession != null && rawSession.isNotEmpty) {
      final s = jsonDecode(rawSession) as Map<String, dynamic>;
      _currentSession = AuthSession(
        userId: s['userId'] as String,
        email: s['email'] as String,
        fullName: s['fullName'] as String,
        role: UserRole.values.byName(s['role'] as String),
        expiresAt: DateTime.parse(s['expiresAt'] as String),
      );
    }
  }

  Future<void> _persist() async {
    final encodedAccounts = <String, Map<String, String>>{};
    for (final entry in _accounts.entries) {
      encodedAccounts[entry.key] = {
        'userId': entry.value.userId,
        'fullName': entry.value.fullName,
        'salt': entry.value.salt,
        'passwordDigest': entry.value.passwordDigest,
        'role': entry.value.role.name,
      };
    }
    await _storage.write(_accountsKey, jsonEncode(encodedAccounts));

    final s = _currentSession;
    if (s == null) {
      await _storage.delete(_sessionKey);
    } else {
      await _storage.write(
        _sessionKey,
        jsonEncode({
          'userId': s.userId,
          'email': s.email,
          'fullName': s.fullName,
          'role': s.role.name,
          'expiresAt': s.expiresAt.toIso8601String(),
        }),
      );
    }
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    await _ensureLoaded();
    final normalized = email.trim().toLowerCase();
    final record = _accounts[normalized];
    if (record == null || record.passwordDigest != _digest(record.salt, password)) {
      throw const AuthException(
        AuthErrorCode.invalidCredentials,
        'Invalid email or password.',
      );
    }

    _currentSession = AuthSession(
      userId: record.userId,
      email: normalized,
      fullName: record.fullName,
      role: record.role,
      expiresAt: _clock().add(sessionDuration),
    );
    await _persist();
    return _currentSession!;
  }

  @override
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String password,
    UserRole role = UserRole.driver,
  }) async {
    await _ensureLoaded();
    final normalized = email.trim().toLowerCase();
    if (_accounts.containsKey(normalized)) {
      throw const AuthException(
        AuthErrorCode.duplicateAccount,
        'An account with this email already exists.',
      );
    }

    // Never allow client-side self-registration as administrator.
    if (role == UserRole.admin) {
      throw const AuthException(
        AuthErrorCode.validationError,
        'Administrator accounts cannot be self-registered.',
      );
    }

    _counter++;
    final userId = 'usr_$_counter';
    final salt = 'local_salt_$userId';
    _accounts[normalized] = _StoredAccount(
      userId: userId,
      fullName: fullName.trim(),
      salt: salt,
      passwordDigest: _digest(salt, password),
      role: role,
    );

    _currentSession = AuthSession(
      userId: userId,
      email: normalized,
      fullName: fullName.trim(),
      role: role,
      expiresAt: _clock().add(sessionDuration),
    );
    await _persist();
    return _currentSession!;
  }

  @override
  Future<AuthSession?> restoreSession() async {
    await _ensureLoaded();
    final session = _currentSession;
    if (session == null) return null;
    if (session.isExpired(now: _clock())) {
      _currentSession = null;
      await _persist();
      throw const AuthException(
        AuthErrorCode.sessionExpired,
        'Your session has expired. Please sign in again.',
      );
    }
    return session;
  }

  @override
  Future<void> logout() async {
    await _ensureLoaded();
    _currentSession = null;
    await _persist();
  }

  // Lightweight deterministic digest for local-only storage avoidance of
  // plaintext. Production MUST use Argon2/bcrypt/scrypt on the backend.
  String _digest(String salt, String password) {
    final bytes = utf8.encode('$salt:$password');
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}

class _StoredAccount {
  const _StoredAccount({
    required this.userId,
    required this.fullName,
    required this.salt,
    required this.passwordDigest,
    required this.role,
  });

  final String userId;
  final String fullName;
  final String salt;
  final String passwordDigest;
  final UserRole role;
}

/// Manages active authentication state and validation rules.
class AuthController extends ChangeNotifier {
  AuthController({required this.repository});

  final AuthRepository repository;
  AuthSession? _session;
  bool _isBusy = false;
  String? _errorMessage;

  AuthSession? get session => _session;
  bool get isAuthenticated => _session != null && !_session!.isExpired();
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  static String? validateEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Email is required.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if ((value ?? '').isEmpty) return 'Password is required.';
    if (value!.length < 8) return 'Password must be at least 8 characters.';
    return null;
  }

  static String? validateName(String? value) {
    if ((value ?? '').trim().length < 2) {
      return 'Enter your full name.';
    }
    return null;
  }

  Future<bool> login({required String email, required String password}) async {
    _setBusy(true);
    try {
      _session = await repository.login(email: email, password: password);
      _errorMessage = null;
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unable to sign in right now. Please try again.';
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    UserRole role = UserRole.driver,
  }) async {
    _setBusy(true);
    try {
      _session = await repository.register(
        fullName: fullName,
        email: email,
        password: password,
        role: role,
      );
      _errorMessage = null;
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unable to create account right now. Please try again.';
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> restore() async {
    _setBusy(true);
    try {
      _session = await repository.restoreSession();
      _errorMessage = null;
    } on AuthException catch (e) {
      _session = null;
      _errorMessage = e.message;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> logout() async {
    await repository.logout();
    _session = null;
    _errorMessage = null;
    notifyListeners();
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }
}
