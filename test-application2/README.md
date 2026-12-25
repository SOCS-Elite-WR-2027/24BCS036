# BreakdownBuddy

A Flutter roadside assistance mobile application built incrementally across 25 auditable phases.

## Stack
- **Mobile Framework:** Flutter `3.50.4` (stable), Dart `3.14.4`, Material 3 (`package:material_ui/material_ui.dart`)
- **App Root:** `test-application2/Source-Code/`
- **Backend / Database / Payments:** Not yet provisioned; typed client boundaries, reference SQL schema, and honest unconfigured states are included.

## Implemented Features
- Material 3 light/dark design system and reusable accessible components (`lib/core/theme/`, `lib/core/widgets/`)
- Role-aware navigation with auth and role guards (`lib/core/navigation/`)
- Splash and onboarding (`lib/features/onboarding/`)
- Local auth repository and session expiry handling (`lib/features/auth/`)
- Driver profile & vehicles with ownership enforcement (`lib/features/driver/`)
- Driver dashboard with 5 configured roadside categories (`lib/features/driver/`, `lib/features/services/`)
- Location permission rationale, coordinate validation, Haversine distance, and manual fallback (`lib/features/location/`)
- Verified-provider discovery without fake data (`lib/features/providers/`)
- Pricing estimates with distance rules and quote-required labels (`lib/features/services/`)
- Assistance booking, duplicate prevention, atomic acceptance, and valid status transitions (`lib/features/booking/`)
- Provider registration (pending verification) and request management dashboard (`lib/features/providers/`)
- Consent-based tracking, freshness checks, and non-live ETA approximations (`lib/features/tracking/`)
- Private emergency contacts with manual entry and user-confirmed dialer prompt (`lib/features/contacts/`)
- Offline safety-first roadside troubleshooting guides (`lib/features/guides/`)
- Deduplicated, privacy-safe in-app notifications (`lib/features/notifications/`)
- Typed API client contracts (`lib/core/network/`)
- Reference data-preserving SQL schema (`database/migrations/001_initial_schema.sql`)
- Honest non-payment screen (`lib/features/payments/`)

## Quick Start
```powershell
cd test-application2\Source-Code
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8080
```

## Documentation
- [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md)
- [PHASE_PROGRESS.md](PHASE_PROGRESS.md)
- [PROJECT_REPORT.md](PROJECT_REPORT.md)
- [GIT_WORKFLOW.md](GIT_WORKFLOW.md)
- [SETUP.md](SETUP.md)
- [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md)
- [NAVIGATION_MAP.md](NAVIGATION_MAP.md)
- [API_CONTRACTS.md](API_CONTRACTS.md)
- [DATABASE_GUIDE.md](DATABASE_GUIDE.md)
- [SECURITY_AUDIT.md](SECURITY_AUDIT.md)
- [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md)
