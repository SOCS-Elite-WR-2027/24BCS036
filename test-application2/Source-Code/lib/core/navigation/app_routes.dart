/// User roles supported by BreakdownBuddy.
enum UserRole { driver, provider, admin }

/// Central route names for driver, provider, and admin flows.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/auth/login';
  static const String adminLogin = '/auth/admin-login';
  static const String register = '/auth/register';

  // Driver group
  static const String driverDashboard = '/driver/dashboard';
  static const String driverProfile = '/driver/profile';
  static const String driverVehicles = '/driver/vehicles';
  static const String driverLocation = '/driver/location';
  static const String driverProviders = '/driver/providers';
  static const String driverPricing = '/driver/pricing';
  static const String driverBooking = '/driver/booking';
  static const String driverRequests = '/driver/requests';
  static const String driverTracking = '/driver/tracking';
  static const String driverEmergencyContacts = '/driver/emergency-contacts';
  static const String driverGuides = '/driver/guides';
  static const String driverSosToolkit = '/driver/sos-toolkit';
  static const String driverNotifications = '/driver/notifications';
  static const String driverPayments = '/driver/payments';

  // Provider group
  static const String providerDashboard = '/provider/dashboard';
  static const String providerProfile = '/provider/profile';

  // Admin group
  static const String adminDashboard = '/admin/dashboard';

  static const Set<String> publicRoutes = {
    splash,
    onboarding,
    login,
    adminLogin,
    register,
  };

  static bool isDriverRoute(String route) => route.startsWith('/driver/');
  static bool isProviderRoute(String route) => route.startsWith('/provider/');
  static bool isAdminRoute(String route) => route.startsWith('/admin/');

  static String homeForRole(UserRole role) => switch (role) {
        UserRole.driver => driverDashboard,
        UserRole.provider => providerDashboard,
        UserRole.admin => adminDashboard,
      };
}
