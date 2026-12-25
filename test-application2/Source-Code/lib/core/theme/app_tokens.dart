import 'package:material_ui/material_ui.dart';

/// Shared visual tokens for BreakdownBuddy.
///
/// Centralizes colors, spacing, radii, and touch-target minimums so screens
/// remain consistent across light and dark modes.
abstract final class AppTokens {
  // Brand palette — high-contrast amber/slate suited for roadside assistance.
  static const Color primary = Color(0xFFB45309); // Deep amber (WCAG AA on white)
  static const Color primaryLight = Color(0xFFF59E0B); // Bright amber (dark mode)
  static const Color secondary = Color(0xFF0F172A); // Deep slate
  static const Color danger = Color(0xFFB91C1C); // Emergency red
  static const Color success = Color(0xFF15803D); // Verified / completed green
  static const Color warning = Color(0xFFA16207); // Caution amber
  static const Color info = Color(0xFF1D4ED8); // Informational blue

  // Light surfaces
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextMuted = Color(0xFF475569);

  // Dark surfaces
  static const Color darkBackground = Color(0xFF0B1220);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkBorder = Color(0xFF334155);
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // Spacing scale
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  // Border radii
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusPill = 999;

  // Elevation
  static const double elevationNone = 0;
  static const double elevationCard = 1;

  // Accessibility
  static const double minTouchTarget = 48;
}
