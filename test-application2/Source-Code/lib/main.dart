import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'core/navigation/app_router.dart';
import 'core/navigation/app_routes.dart';
import 'core/network/api_client.dart';
import 'core/storage/key_value_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/admin/admin_dashboard_screen.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_screens.dart';
import 'features/booking/booking_models.dart';
import 'features/booking/booking_screens.dart';
import 'features/contacts/emergency_contacts.dart';
import 'features/driver/driver_dashboard_screen.dart';
import 'features/driver/driver_models.dart';
import 'features/driver/driver_screens.dart';
import 'features/guides/troubleshooting_guides.dart';
import 'features/location/location_models.dart';
import 'features/location/location_screen.dart';
import 'features/notifications/notification_service.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/onboarding_store.dart';
import 'features/onboarding/splash_screen.dart';
import 'features/payments/payment_models.dart';
import 'features/payments/payments_screen.dart';
import 'features/providers/nearby_providers_screen.dart';
import 'features/providers/provider_dashboard_screen.dart';
import 'features/providers/provider_models.dart';
import 'features/providers/provider_profile_screen.dart';
import 'features/safety/sos_toolkit_screen.dart';
import 'features/services/service_details_screen.dart';
import 'features/services/service_models.dart';
import 'features/tracking/tracking_screen.dart';
import 'features/tracking/tracking_service.dart';

void main() {
  runApp(const BreakdownBuddyApp());
}

class BreakdownBuddyApp extends StatefulWidget {
  const BreakdownBuddyApp({
    super.key,
    this.onboardingStore,
    this.authController,
    this.storage,
  });

  final OnboardingStore? onboardingStore;
  final AuthController? authController;
  final KeyValueStorage? storage;

  @override
  State<BreakdownBuddyApp> createState() => _BreakdownBuddyAppState();
}

class _BreakdownBuddyAppState extends State<BreakdownBuddyApp> {
  static const String _apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const bool _isProduction = bool.fromEnvironment('IS_PRODUCTION');

  late final String _resolvedApiBaseUrl = _resolveApiBaseUrl();

  String _resolveApiBaseUrl() {
    final configured = _apiBaseUrl.trim();
    if (configured.isNotEmpty) return configured;
    // In local web development (never in production or Android builds),
    // automatically connect to the local backend API on port 8081.
    if (!_isProduction &&
        kIsWeb &&
        (Uri.base.host == 'localhost' || Uri.base.host == '127.0.0.1')) {
      return 'http://127.0.0.1:8081';
    }
    return '';
  }

  late final ApiConfig _apiConfig = ApiConfig(
    baseUrl: _resolvedApiBaseUrl,
    isProduction: _isProduction,
  );

  late final HttpApiClient? _apiClient =
      _apiConfig.isConfigured && _apiConfig.validate() == null
          ? HttpApiClient(config: _apiConfig)
          : null;

  late final KeyValueStorage _storage =
      widget.storage ?? KeyValueStorage.platform();

  late final OnboardingStore _onboardingStore =
      widget.onboardingStore ?? PersistentOnboardingStore(_storage);

  late final AuthController _authController = widget.authController ??
      AuthController(
        repository: _apiClient != null
            ? RemoteAuthRepository(apiClient: _apiClient, storage: _storage)
            : LocalAuthRepository(storage: _storage),
      );

  late final DriverRepository _driverRepository =
      DriverRepository(storage: _storage);
  late final ProviderRepository _providerRepository = ProviderRepository(
    storage: _storage,
    apiClient: _apiClient,
    tokenProvider: () => _authController.session?.token,
    roleProvider: () => _authController.session?.role,
  );
  late final BookingRepository _bookingRepository =
      BookingRepository(storage: _storage);
  late final EmergencyContactsRepository _contactsRepository =
      EmergencyContactsRepository(storage: _storage);
  late final NotificationService _notificationService =
      NotificationService(storage: _storage);
  late final PaymentRepository _paymentRepository =
      PaymentRepository(storage: _storage);
  final TrackingService _trackingService = TrackingService();
  final LocationService _locationService = LocationService.platform();

  ServiceCategoryId _selectedCategory = ServiceCategoryId.mechanic;
  SelectedLocation? _selectedLocation;

  late final AppRouter _router = AppRouter(
    authProvider: () => RouteAuthContext(
      isAuthenticated: _authController.isAuthenticated,
      role: _authController.session?.role,
    ),
    overrides: {
      AppRoutes.splash: (_) => SplashScreen(
            onboardingStore: _onboardingStore,
            isAuthenticated: _authController.isAuthenticated,
            role: _authController.session?.role,
            onBeforeResolve: () async {
              await _authController.restore();
              await _driverRepository.load();
              await _providerRepository.load();
              await _bookingRepository.load();
              await _contactsRepository.load();
              await _notificationService.load();
              await _paymentRepository.load();
            },
            isAuthenticatedProvider: () => _authController.isAuthenticated,
            roleProvider: () => _authController.session?.role,
          ),
      AppRoutes.onboarding: (_) => OnboardingScreen(
            onboardingStore: _onboardingStore,
          ),
      AppRoutes.login: (_) => LoginScreen(authController: _authController),
      AppRoutes.adminLogin: (_) => LoginScreen(
            authController: _authController,
            adminPortal: true,
          ),
      AppRoutes.register: (_) =>
          RegisterScreen(authController: _authController),
      AppRoutes.driverDashboard: (ctx) => DriverDashboardScreen(
            authController: _authController,
            selectedLocation: _selectedLocation,
            onCategorySelected: (cat) {
              _selectedCategory = cat.id;
              Navigator.of(ctx).pushNamed(AppRoutes.driverPricing);
            },
          ),
      AppRoutes.driverProfile: (_) => DriverProfileScreen(
            authController: _authController,
            driverRepository: _driverRepository,
          ),
      AppRoutes.driverVehicles: (_) => DriverVehiclesScreen(
            authController: _authController,
            driverRepository: _driverRepository,
          ),
      AppRoutes.driverLocation: (ctx) => LocationScreen(
            locationService: _locationService,
            initialLocation: _selectedLocation,
            onLocationConfirmed: (loc) {
              setState(() => _selectedLocation = loc);
              Navigator.of(ctx).pop();
            },
          ),
      AppRoutes.driverProviders: (_) => NearbyProvidersScreen(
            providerRepository: _providerRepository,
            selectedService: _selectedCategory,
            driverLocation: _selectedLocation?.coordinates,
          ),
      AppRoutes.driverPricing: (ctx) => ServiceDetailsScreen(
            category: ServiceCatalog.byId(_selectedCategory),
            onProceedToBooking: () =>
                Navigator.of(ctx).pushNamed(AppRoutes.driverBooking),
          ),
      AppRoutes.driverBooking: (_) => BookingScreen(
            authController: _authController,
            bookingRepository: _bookingRepository,
            providerRepository: _providerRepository,
            notificationService: _notificationService,
            initialCategory: _selectedCategory,
            initialLocation: _selectedLocation,
          ),
      AppRoutes.driverRequests: (_) => DriverRequestsScreen(
            authController: _authController,
            bookingRepository: _bookingRepository,
          ),
      AppRoutes.driverTracking: (_) => TrackingScreen(
            authController: _authController,
            bookingRepository: _bookingRepository,
            trackingService: _trackingService,
          ),
      AppRoutes.driverEmergencyContacts: (_) => EmergencyContactsScreen(
            authController: _authController,
            contactsRepository: _contactsRepository,
          ),
      AppRoutes.driverGuides: (_) => const TroubleshootingGuidesScreen(),
      AppRoutes.driverSosToolkit: (_) => SosToolkitScreen(
            selectedLocation: _selectedLocation,
            driverName: _authController.session?.fullName ?? 'Driver',
            driverUserId: _authController.session?.userId,
            locationService: _locationService,
            contactsRepository: _contactsRepository,
          ),
      AppRoutes.driverNotifications: (_) => NotificationsScreen(
            authController: _authController,
            notificationService: _notificationService,
          ),
      AppRoutes.driverPayments: (_) => PaymentsScreen(
            authController: _authController,
            paymentRepository: _paymentRepository,
          ),
      AppRoutes.providerDashboard: (_) => ProviderDashboardScreen(
            authController: _authController,
            providerRepository: _providerRepository,
            bookingRepository: _bookingRepository,
            notificationService: _notificationService,
            trackingService: _trackingService,
            locationService: _locationService,
          ),
      AppRoutes.providerProfile: (_) => ProviderProfileScreen(
            authController: _authController,
            providerRepository: _providerRepository,
          ),
      AppRoutes.adminDashboard: (_) => AdminDashboardScreen(
            authController: _authController,
            providerRepository: _providerRepository,
            bookingRepository: _bookingRepository,
          ),
    },
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BreakdownBuddy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      initialRoute: AppRoutes.splash,
      onGenerateRoute: _router.onGenerateRoute,
    );
  }
}
