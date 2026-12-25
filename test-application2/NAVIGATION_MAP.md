# BreakdownBuddy — Navigation Map

Centralized in `Source-Code/lib/core/navigation/app_routes.dart` and `app_router.dart`.

## Public Routes
- `/` — Splash / launch
- `/onboarding` — First-launch introduction
- `/auth/login` — Sign in
- `/auth/register` — Account registration

## Driver Routes (authenticated)
- `/driver/dashboard`, `/driver/profile`, `/driver/vehicles`, `/driver/location`, `/driver/providers`, `/driver/pricing`, `/driver/booking`, `/driver/requests`, `/driver/tracking`, `/driver/emergency-contacts`, `/driver/guides`, `/driver/notifications`, `/driver/payments`

## Provider Routes (`provider` or `admin`)
- `/provider/dashboard`, `/provider/profile`

## Admin Routes (`admin` only)
- `/admin/dashboard`

## Guards
- Unauthenticated access to any non-public route redirects to `/auth/login`.
- Role mismatches render `Access Restricted`.
- Unknown routes render `NotFoundScreen`.
