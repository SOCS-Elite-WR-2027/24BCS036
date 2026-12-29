import '../../core/navigation/app_routes.dart';

/// Authenticated user session snapshot.
class AuthSession {
  const AuthSession({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.role,
    required this.expiresAt,
    this.token,
  });

  final String userId;
  final String email;
  final String fullName;
  final UserRole role;
  final DateTime expiresAt;
  final String? token;

  bool isExpired({DateTime? now}) => (now ?? DateTime.now()).isAfter(expiresAt);
}

enum AuthErrorCode {
  invalidCredentials,
  duplicateAccount,
  validationError,
  sessionExpired,
  networkUnavailable,
  serverNotConfigured,
}

class AuthException implements Exception {
  const AuthException(this.code, this.message);

  final AuthErrorCode code;
  final String message;

  @override
  String toString() => message;
}

/// Abstract authentication source of truth.
abstract class AuthRepository {
  Future<AuthSession> login({required String email, required String password});
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String password,
    UserRole role = UserRole.driver,
  });
  Future<AuthSession?> restoreSession();
  Future<void> logout();
}
