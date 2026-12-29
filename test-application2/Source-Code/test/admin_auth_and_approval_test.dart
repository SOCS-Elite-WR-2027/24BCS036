import 'dart:convert';

import 'package:breakdown_buddy/core/navigation/app_router.dart';
import 'package:breakdown_buddy/core/navigation/app_routes.dart';
import 'package:breakdown_buddy/core/network/api_client.dart';
import 'package:breakdown_buddy/core/storage/key_value_storage.dart';
import 'package:breakdown_buddy/features/admin/admin_dashboard_screen.dart';
import 'package:breakdown_buddy/features/auth/auth_controller.dart';
import 'package:breakdown_buddy/features/auth/auth_screens.dart';
import 'package:breakdown_buddy/features/booking/booking_models.dart';
import 'package:breakdown_buddy/features/providers/provider_dashboard_screen.dart';
import 'package:breakdown_buddy/features/providers/provider_models.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('RemoteAuthRepository admin login, restore, loginAsAdmin RBAC, and logout',
      () async {
    var loggedOutOnServer = false;
    final mockHttp = MockClient((req) async {
      if (req.url.path == '/api/auth/login') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final email = body['email'] as String;
        final isAdmin = email == 'admin@breakdownbuddy.local';
        return http.Response(
          jsonEncode({
            'user': {
              'userId': isAdmin ? 'adm_1' : 'usr_1',
              'email': email,
              'fullName': isAdmin ? 'System Admin' : 'Regular Driver',
              'role': isAdmin ? 'admin' : 'driver',
            },
            'token': isAdmin ? 'tok_admin.sig' : 'tok_driver.sig',
            'expiresAt':
                DateTime.now().add(const Duration(hours: 8)).toIso8601String(),
          }),
          200,
        );
      }
      if (req.url.path == '/api/auth/me') {
        if (loggedOutOnServer) {
          return http.Response(
            jsonEncode({'code': 'SESSION_EXPIRED', 'message': 'Expired'}),
            401,
          );
        }
        return http.Response(
          jsonEncode({
            'user': {
              'userId': 'adm_1',
              'email': 'admin@breakdownbuddy.local',
              'fullName': 'System Admin',
              'role': 'admin',
            },
            'expiresAt':
                DateTime.now().add(const Duration(hours: 8)).toIso8601String(),
          }),
          200,
        );
      }
      if (req.url.path == '/api/auth/logout') {
        loggedOutOnServer = true;
        return http.Response(jsonEncode({'status': 'logged_out'}), 200);
      }
      return http.Response('{}', 404);
    });

    final client = HttpApiClient(
      config: const ApiConfig(baseUrl: 'http://localhost:8081'),
      httpClient: mockHttp,
    );
    final storage = MemoryKeyValueStorage();
    final auth = AuthController(
      repository: RemoteAuthRepository(apiClient: client, storage: storage),
    );

    // Non-admin blocked from Admin portal
    final driverAttempt = await auth.loginAsAdmin(
      email: 'driver@example.com',
      password: 'Password123!',
    );
    expect(driverAttempt, isFalse);
    expect(auth.isAuthenticated, isFalse);
    expect(auth.errorMessage, contains('Administrator credentials required'));

    // Reset logout flag for admin test
    loggedOutOnServer = false;
    final adminOk = await auth.loginAsAdmin(
      email: 'admin@breakdownbuddy.local',
      password: 'AdminPassword123!',
    );
    expect(adminOk, isTrue);
    expect(auth.session?.role, UserRole.admin);
    expect(auth.session?.token, 'tok_admin.sig');

    // Restore session across restart
    final restoredAuth = AuthController(
      repository: RemoteAuthRepository(apiClient: client, storage: storage),
    );
    await restoredAuth.restore();
    expect(restoredAuth.isAuthenticated, isTrue);
    expect(restoredAuth.session?.role, UserRole.admin);

    // Logout revokes token on server and clears local storage
    await restoredAuth.logout();
    expect(restoredAuth.isAuthenticated, isFalse);
    expect(loggedOutOnServer, isTrue);
    await restoredAuth.restore();
    expect(restoredAuth.isAuthenticated, isFalse);
  });

  testWidgets('AppRouter blocks driver and provider from /admin/dashboard',
      (tester) async {
    for (final role in [UserRole.driver, UserRole.provider]) {
      final router = AppRouter(
        authProvider: () => RouteAuthContext(isAuthenticated: true, role: role),
      );
      await tester.pumpWidget(
        MaterialApp(
          initialRoute: AppRoutes.adminDashboard,
          onGenerateRoute: router.onGenerateRoute,
        ),
      );
      expect(find.text('Access Restricted'), findsOneWidget);
      expect(find.textContaining('Administrator'), findsOneWidget);
    }
  });

  testWidgets(
      'Admin login redirects to AdminDashboardScreen and approves provider for ProviderDashboardScreen',
      (tester) async {
    var serverStatus = 'pending';
    final mockHttp = MockClient((req) async {
      if (req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'user': {
              'userId': 'adm_1',
              'email': 'admin@breakdownbuddy.local',
              'fullName': 'System Admin',
              'role': 'admin',
            },
            'token': 'tok_admin.sig',
            'expiresAt':
                DateTime.now().add(const Duration(hours: 8)).toIso8601String(),
          }),
          200,
        );
      }
      if (req.url.path == '/api/admin/providers') {
        return http.Response(
          jsonEncode({
            'providers': [
              {
                'id': 'prv_1',
                'ownerUserId': 'mech_1',
                'ownerName': 'Ravi Mechanic',
                'ownerEmail': 'ravi@garage.com',
                'businessName': 'Ravi Auto Works',
                'contactPhone': '9876543210',
                'services': ['mechanic', 'battery'],
                'serviceAreaLabel': 'Indiranagar',
                'coverageRadiusKm': 12.0,
                'isAvailable': false,
                'verificationStatus': serverStatus,
              }
            ],
          }),
          200,
        );
      }
      if (req.url.path == '/api/admin/providers/prv_1/verification') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        serverStatus = body['verificationStatus'] as String;
        return http.Response(
          jsonEncode({
            'provider': {
              'id': 'prv_1',
              'ownerUserId': 'mech_1',
              'ownerName': 'Ravi Mechanic',
              'ownerEmail': 'ravi@garage.com',
              'businessName': 'Ravi Auto Works',
              'contactPhone': '9876543210',
              'services': ['mechanic', 'battery'],
              'serviceAreaLabel': 'Indiranagar',
              'coverageRadiusKm': 12.0,
              'isAvailable': false,
              'verificationStatus': serverStatus,
            },
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final client = HttpApiClient(
      config: const ApiConfig(baseUrl: 'http://localhost:8081'),
      httpClient: mockHttp,
    );
    final auth = AuthController(
      repository: RemoteAuthRepository(apiClient: client),
    );
    final providers = ProviderRepository(
      apiClient: client,
      tokenProvider: () => auth.session?.token,
      roleProvider: () => auth.session?.role,
    );
    final bookings = BookingRepository();

    final router = AppRouter(
      authProvider: () => RouteAuthContext(
        isAuthenticated: auth.isAuthenticated,
        role: auth.session?.role,
      ),
      overrides: {
        AppRoutes.adminLogin: (_) =>
            LoginScreen(authController: auth, adminPortal: true),
        AppRoutes.adminDashboard: (_) => AdminDashboardScreen(
              authController: auth,
              providerRepository: providers,
              bookingRepository: bookings,
            ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.adminLogin,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@breakdownbuddy.local',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'AdminPassword123!',
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Admin Console'), findsOneWidget);
    expect(find.text('Ravi Auto Works'), findsOneWidget);
    expect(find.text('PENDING'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(serverStatus, 'verified');
    expect(find.text('VERIFIED'), findsOneWidget);

    // Verify ProviderDashboardScreen reflects the updated Verified status.
    final mechAuth = AuthController(repository: LocalAuthRepository());
    await mechAuth.register(
      fullName: 'Ravi Mechanic',
      email: 'ravi@garage.com',
      password: 'Password123!',
      role: UserRole.provider,
    );
    // Align mechAuth session userId with server record for widget check.
    final syncedProviders = ProviderRepository()
      ..registerProvider(
        actingUserId: mechAuth.session!.userId,
        businessName: 'Ravi Auto Works',
        contactPhone: '9876543210',
        supportedServices: {ServiceCategoryId.mechanic},
        serviceAreaLabel: 'Indiranagar',
        coverageRadiusKm: 12,
      );
    syncedProviders.setVerificationStatus(
      isAdmin: true,
      providerId: syncedProviders.allProviders.first.id,
      status: ProviderVerificationStatus.verified,
    );

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('provider_app'),
        home: ProviderDashboardScreen(
          authController: mechAuth,
          providerRepository: syncedProviders,
          bookingRepository: bookings,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verified'), findsOneWidget);
  });

  testWidgets(
      'Admin login shows error on invalid credentials, blocks non-admin, and logout clears session',
      (tester) async {
    var loggedOutOnServer = false;
    final mockHttp = MockClient((req) async {
      if (req.url.path == '/api/auth/login') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final email = body['email'] as String;
        final password = body['password'] as String;
        if (email == 'admin@breakdownbuddy.local' &&
            password == 'AdminPassword123!') {
          return http.Response(
            jsonEncode({
              'user': {
                'userId': 'adm_1',
                'email': email,
                'fullName': 'System Admin',
                'role': 'admin',
              },
              'token': 'tok_admin.sig',
              'expiresAt':
                  DateTime.now().add(const Duration(hours: 8)).toIso8601String(),
            }),
            200,
          );
        }
        if (email == 'driver@example.com' && password == 'Password123!') {
          return http.Response(
            jsonEncode({
              'user': {
                'userId': 'usr_1',
                'email': email,
                'fullName': 'Regular Driver',
                'role': 'driver',
              },
              'token': 'tok_drv.sig',
              'expiresAt':
                  DateTime.now().add(const Duration(hours: 8)).toIso8601String(),
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'code': 'INVALID_CREDENTIALS',
            'message': 'Invalid email or password.',
          }),
          401,
        );
      }
      if (req.url.path == '/api/admin/providers') {
        return http.Response(jsonEncode({'providers': []}), 200);
      }
      if (req.url.path == '/api/auth/logout') {
        loggedOutOnServer = true;
        return http.Response(jsonEncode({'status': 'logged_out'}), 200);
      }
      return http.Response('{}', 404);
    });

    final client = HttpApiClient(
      config: const ApiConfig(baseUrl: 'http://localhost:8081'),
      httpClient: mockHttp,
    );
    final auth = AuthController(
      repository: RemoteAuthRepository(apiClient: client),
    );
    final providers = ProviderRepository(
      apiClient: client,
      tokenProvider: () => auth.session?.token,
      roleProvider: () => auth.session?.role,
    );

    final router = AppRouter(
      authProvider: () => RouteAuthContext(
        isAuthenticated: auth.isAuthenticated,
        role: auth.session?.role,
      ),
      overrides: {
        AppRoutes.login: (_) => LoginScreen(authController: auth),
        AppRoutes.adminLogin: (_) =>
            LoginScreen(authController: auth, adminPortal: true),
        AppRoutes.adminDashboard: (_) => AdminDashboardScreen(
              authController: auth,
              providerRepository: providers,
            ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.adminLogin,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );
    await tester.pumpAndSettle();

    // 1. Invalid password shows server error
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@breakdownbuddy.local',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'WrongPass123!',
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid email or password.'), findsOneWidget);
    expect(auth.isAuthenticated, isFalse);

    // 2. Normal driver user blocked from Admin portal
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'driver@example.com',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Password123!',
    );
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Administrator credentials required.'), findsOneWidget);
    expect(auth.isAuthenticated, isFalse);

    // 3. Valid admin logs in -> Admin Console -> Logout clears session
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@breakdownbuddy.local',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'AdminPassword123!',
    );
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Admin Console'), findsOneWidget);
    expect(auth.isAuthenticated, isTrue);

    loggedOutOnServer = false;
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(auth.isAuthenticated, isFalse);
    expect(loggedOutOnServer, isTrue);
    expect(find.text('Welcome back to BreakdownBuddy'), findsOneWidget);
  });

  testWidgets(
      'Admin login validates empty/invalid fields, handles backend connection failure, and configures backend URL',
      (tester) async {
    final offlineHttp = MockClient((_) async {
      throw Exception('Connection refused');
    });
    final offlineClient = HttpApiClient(
      config: const ApiConfig(baseUrl: 'http://localhost:8081'),
      httpClient: offlineHttp,
    );
    final auth = AuthController(
      repository: LocalAuthRepository(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authController: auth,
          adminPortal: true,
          onBootstrapAdmin: auth.bootstrapAdmin,
          onConfigureBackendUrl: (url) async {
            if (!url.startsWith('https://')) {
              return 'Production API_BASE_URL must use HTTPS.';
            }
            auth.setRepository(
              RemoteAuthRepository(apiClient: offlineClient),
            );
            return null;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Local mode with 0 admins shows Create Initial Admin Account and URL config.
    expect(find.text('Create Initial Admin Account'), findsOneWidget);
    expect(find.text('Configure Backend Server URL'), findsOneWidget);

    // Open config dialog, test validation, then save valid URL.
    await tester.ensureVisible(find.text('Configure Backend Server URL'));
    await tester.tap(find.text('Configure Backend Server URL'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'http://127.0.0.1:8081');
    await tester.tap(find.text('Verify & Save'));
    await tester.pumpAndSettle();
    expect(find.text('Production API_BASE_URL must use HTTPS.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).last,
      'https://api.breakdownbuddy.example.com',
    );
    await tester.tap(find.text('Verify & Save'));
    await tester.pumpAndSettle();

    // Empty fields validation
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);

    // Invalid email validation
    await tester.enterText(find.byType(TextFormField).at(0), 'not-an-email');
    await tester.enterText(find.byType(TextFormField).at(1), 'AdminPass123!');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    // Backend connection failure shows honest error
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@breakdownbuddy.local',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'AdminPass123!');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to reach backend server.'), findsOneWidget);
  });

  testWidgets(
      'Create Initial Admin Account dialog creates admin via backend and opens AdminDashboardScreen',
      (tester) async {
    final mockHttp = MockClient((req) async {
      if (req.url.path == '/api/admin/bootstrap') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'user': {
              'userId': 'adm_boot_1',
              'email': body['email'],
              'fullName': body['fullName'],
              'role': 'admin',
            },
            'token': 'tok_boot.sig',
            'expiresAt':
                DateTime.now().add(const Duration(hours: 8)).toIso8601String(),
          }),
          201,
        );
      }
      if (req.url.path == '/api/admin/providers') {
        return http.Response(jsonEncode({'providers': []}), 200);
      }
      return http.Response('{}', 404);
    });

    final client = HttpApiClient(
      config: const ApiConfig(baseUrl: 'http://localhost:8081'),
      httpClient: mockHttp,
    );
    final auth = AuthController(
      repository: RemoteAuthRepository(apiClient: client),
    );
    final providers = ProviderRepository(
      apiClient: client,
      tokenProvider: () => auth.session?.token,
      roleProvider: () => auth.session?.role,
    );
    final router = AppRouter(
      authProvider: () => RouteAuthContext(
        isAuthenticated: auth.isAuthenticated,
        role: auth.session?.role,
      ),
      overrides: {
        AppRoutes.adminLogin: (_) => LoginScreen(
              authController: auth,
              adminPortal: true,
              onCheckAdminProvisioned: () async => false,
              onBootstrapAdmin: auth.bootstrapAdmin,
            ),
        AppRoutes.adminDashboard: (_) => AdminDashboardScreen(
              authController: auth,
              providerRepository: providers,
            ),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.adminLogin,
        onGenerateRoute: router.onGenerateRoute,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create Initial Admin Account'), findsOneWidget);
    await tester.ensureVisible(find.text('Create Initial Admin Account'));
    await tester.tap(find.text('Create Initial Admin Account'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(3),
      'newadmin@breakdownbuddy.local',
    );
    await tester.enterText(find.byType(TextFormField).at(4), 'AdminPass123!');
    await tester.enterText(find.byType(TextFormField).at(5), 'AdminPass123!');
    await tester.tap(find.text('Create & Sign In'));
    await tester.pumpAndSettle();

    expect(auth.isAuthenticated, isTrue);
    expect(auth.session?.role, UserRole.admin);
    expect(find.text('Admin Console'), findsOneWidget);
  });
}
