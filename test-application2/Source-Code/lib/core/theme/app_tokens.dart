import 'package:material_ui/material_ui.dart';

/// Shared visual tokens for BreakdownBuddy.
///
/// Centralizes colors, spacing, radii, layout constraints, and touch-target
/// minimums so screens remain consistent across light, dark, mobile, and web.
abstract final class AppTokens {
  // Brand palette — high-contrast amber/slate suited for roadside assistance.
  static const Color primary = Color(0xFFD97706); // Rich amber
  static const Color primaryLight = Color(0xFFF59E0B); // Bright amber (dark mode)
  static const Color secondary = Color(0xFF0F172A); // Deep slate
  static const Color danger = Color(0xFFDC2626); // Emergency red
  static const Color success = Color(0xFF16A34A); // Verified / completed green
  static const Color warning = Color(0xFFB45309); // Caution amber
  static const Color info = Color(0xFF2563EB); // Informational blue

  // Light surfaces
  static const Color lightBackground = Color(0xFFF1F5F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextMuted = Color(0xFF475569);

  // Dark surfaces
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF151E32);
  static const Color darkBorder = Color(0xFF26334D);
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // Spacing scale
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  // Border radii
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 20;
  static const double radiusPill = 999;

  // Layout widths
  static const double maxAuthWidth = 460;
  static const double maxContentWidth = 920;

  // Elevation
  static const double elevationNone = 0;
  static const double elevationCard = 0;

  // Accessibility
  static const double minTouchTarget = 48;
}
