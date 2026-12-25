import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/core/storage/key_value_storage.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('register, login, duplicate rejection, and logout', () async {
    final controller = AuthController(repository: LocalAuthRepository());

    final registered = await controller.register(
      fullName: 'Asha Driver',
      email: 'asha@example.com',
      password: 'Password123!',
    );
    expect(registered, isTrue);
    expect(controller.isAuthenticated, isTrue);

    final duplicate = await controller.register(
      fullName: 'Asha Again',
      email: 'ASHA@example.com',
      password: 'Password123!',
    );
    expect(duplicate, isFalse);
    expect(controller.errorMessage, contains('already exists'));

    await controller.logout();
    expect(controller.isAuthenticated, isFalse);

    final wrongPw = await controller.login(
      email: 'asha@example.com',
      password: 'WrongPassword',
    );
    expect(wrongPw, isFalse);
    expect(controller.errorMessage, contains('Invalid'));

    final loggedIn = await controller.login(
      email: 'asha@example.com',
      password: 'Password123!',
    );
    expect(loggedIn, isTrue);
    expect(controller.session?.role, UserRole.driver);
  });

  test('cannot self-register as administrator', () async {
    final controller = AuthController(repository: LocalAuthRepository());
    final ok = await controller.register(
      fullName: 'Bad Actor',
      email: 'admin@example.com',
      password: 'Password123!',
      role: UserRole.admin,
    );
    expect(ok, isFalse);
    expect(controller.isAuthenticated, isFalse);
  });

  test('expired session fails restore cleanly', () async {
    var now = DateTime(2026, 12, 25, 10, 0);
    final repo = LocalAuthRepository(
      sessionDuration: const Duration(minutes: 30),
      clock: () => now,
    );
    final controller = AuthController(repository: repo);
    await controller.register(
      fullName: 'Driver',
      email: 'd@example.com',
      password: 'Password123!',
    );

    now = now.add(const Duration(minutes: 31));
    await controller.restore();
    expect(controller.isAuthenticated, isFalse);
    expect(controller.errorMessage, contains('expired'));
  });

  test('created account and session persist across storage restart', () async {
    final sharedStorage = MemoryKeyValueStorage();
    final first = AuthController(
      repository: LocalAuthRepository(storage: sharedStorage),
    );
    expect(
      await first.register(
        fullName: 'Persisted Driver',
        email: 'persist@example.com',
        password: 'Password123!',
      ),
      isTrue,
    );

    // Simulate browser refresh with a fresh repository + controller instance.
    final second = AuthController(
      repository: LocalAuthRepository(storage: sharedStorage),
    );
    await second.restore();
    expect(second.isAuthenticated, isTrue);
    expect(second.session?.email, 'persist@example.com');

    await second.logout();
    expect(
      await second.login(
        email: 'persist@example.com',
        password: 'Password123!',
      ),
      isTrue,
    );
  });
}
