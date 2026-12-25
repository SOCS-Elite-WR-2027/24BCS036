import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/navigation/app_routes.dart';
import 'auth_models.dart';

/// In-memory auth repository for local development and tests.
///
/// NOTE: Does NOT silently sign in on failure and does NOT store raw plaintext
/// passwords in its record map. Replace with a real server-backed
/// [AuthRepository] once a backend endpoint is configured in `.env`.
class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository({
    this.sessionDuration = const Duration(hours: 8),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration sessionDuration;
  final DateTime Function() _clock;
  final Map<String, _StoredAccount> _accounts = {};
  AuthSession? _currentSession;
  int _counter = 0;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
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
    return _currentSession!;
  }

  @override
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String password,
    UserRole role = UserRole.driver,
  }) async {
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
    return _currentSession!;
  }

  @override
  Future<AuthSession?> restoreSession() async {
    final session = _currentSession;
    if (session == null) return null;
    if (session.isExpired(now: _clock())) {
      _currentSession = null;
      throw const AuthException(
        AuthErrorCode.sessionExpired,
        'Your session has expired. Please sign in again.',
      );
    }
    return session;
  }

  @override
  Future<void> logout() async {
    _currentSession = null;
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
