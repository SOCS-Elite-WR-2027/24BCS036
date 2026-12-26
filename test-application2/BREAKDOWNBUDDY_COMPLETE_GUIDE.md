# BreakdownBuddy — Complete Technical & User Guide

> **Single-file reference** covering the entire BreakdownBuddy project: architecture, every feature, every request lifecycle, user flows (Driver, Provider, Admin), security/ownership rules, persistence, testing, and current limitations.

---

## 1. Project Overview & Actual Stack

**BreakdownBuddy** is a roadside assistance application built with **Flutter** (`3.50.4`, Dart `3.14.4`, `package:material_ui/material_ui.dart`) targeting **Android** and **Web**.

It supports five roadside assistance categories:
1. **Mechanic** — on-site inspection and minor roadside diagnostics
2. **Towing** — vehicle recovery to a nearby repair facility
3. **Emergency Fuel** — fuel delivery when the tank runs dry
4. **Flat Tyre** — spare-tyre mounting and pressure check
5. **Dead Battery** — voltage check and jump-start assistance

### Architecture Mode (Important Truth)
- **Current runtime mode:** **Local-first / client-side repositories** with browser `localStorage` persistence on Web (`KeyValueStorage.platform()`).
- **No live backend server, database engine, maps API key, push provider, or payment gateway** is connected yet. Every unconfigured integration fails or displays an honest status (`503 API_NOT_CONFIGURED`, `"Payment gateway not configured"`, `"Interactive map disabled"`), never fake data.

---

## 2. Repository & Source Code Map

### Top-Level (`test-application2/`)
| Path | Purpose |
| :--- | :--- |
| `Source-Code/` | Flutter application (`lib/`, `test/`, `android/`, `web/`, `pubspec.yaml`) |
| `apk/` | Release APK output (`breakdown_buddy-1.0.0.apk`, `47.25 MB`) |
| `database/migrations/001_initial_schema.sql` | Reference SQL schema for future backend deployment |
| `DEVELOPMENT_PLAN.md`, `PHASE_PROGRESS.md`, `PROJECT_REPORT.md` | 25-phase plan, commit tracker, and handover report |
| `API_CONTRACTS.md`, `DATABASE_GUIDE.md`, `SECURITY_AUDIT.md`, `RELEASE_CHECKLIST.md`, `SETUP.md` | Technical reference guides |
| `.env.example` | Safe placeholder environment variable names (no secrets) |

### Application Source (`Source-Code/lib/` — 38 Dart files)

#### `lib/core/` (Shared Infrastructure)
- `navigation/app_routes.dart` — `UserRole` (`driver`, `provider`, `admin`), route constants, `homeForRole()`.
- `navigation/app_router.dart` — `AppRouter` with authentication redirect and role boundary checks (`Access Restricted`, `NotFoundScreen`).
- `network/api_client.dart` — `ApiConfig` (blocks `http://` and `localhost` in production), `ApiResponse<T>`, `ApiError`, and `UnconfiguredApiClient`.
- `storage/key_value_storage.dart`, `key_value_storage_web.dart`, `key_value_storage_stub.dart` — Cross-platform key-value storage (`window.localStorage` via `dart:js_interop` on Web; `MemoryKeyValueStorage` in VM/tests).
- `theme/app_tokens.dart`, `app_theme.dart` — Material 3 light/dark themes, amber/slate palette, 48px minimum touch targets, responsive max-widths (`460px` auth, `920px` content).
- `widgets/app_button.dart`, `app_card.dart`, `app_text_field.dart`, `state_views.dart` — Reusable `AppButton`, `AppCard`, `AppTextField`, `StatusBadge`, `LoadingStateView`, `EmptyStateView`, `ErrorStateView`.

#### `lib/features/` (Feature Modules)
- `onboarding/` — `OnboardingStore` (`InMemoryOnboardingStore`, `PersistentOnboardingStore`), `SplashScreen`, `OnboardingScreen`.
- `auth/` — `AuthSession`, `AuthRepository`, `LocalAuthRepository`, `AuthController`, `LoginScreen`, `RegisterScreen`.
- `driver/` — `DriverProfile`, `Vehicle`, `OwnershipException`, `DriverRepository`, `DriverProfileScreen`, `DriverVehiclesScreen`, `DriverDashboardScreen`.
- `services/` — `AssistanceCategory`, `ServiceCatalog`, `PriceEstimate`, `PricingCalculator`, `ServiceDetailsScreen`.
- `location/` — `GeoPoint` (Haversine distance + coordinate validation), `SelectedLocation`, `LocationService`, `UnconfiguredLocationService`, `LocationScreen`.
- `providers/` — `ProviderProfile`, `ProviderVerificationStatus`, `ProviderRepository`, `NearbyProvidersScreen`, `ProviderProfileScreen`, `ProviderDashboardScreen`.
- `booking/` — `RequestStatus`, `StatusHistoryEntry`, `AssistanceRequest`, `BookingRepository`, `BookingScreen`, `DriverRequestsScreen`.
- `tracking/` — `TrackingSnapshot`, `TrackingService`.
- `contacts/` — `EmergencyContact`, `EmergencyContactsRepository`, `EmergencyContactsScreen`.
- `guides/` — `TroubleshootingGuide`, `TroubleshootingCatalog`, `TroubleshootingGuidesScreen`.
- `notifications/` — `AssistanceNotification`, `NotificationEventType`, `NotificationService`, `NotificationsScreen`.
- `payments/` — `PaymentsScreen` (honest unconfigured notice).
- `main.dart` — `BreakdownBuddyApp` instantiating repositories and wiring all routes into `AppRouter.overrides`.

---

## 3. Startup, Persistence & Navigation Flow

```mermaid
flowchart TD
    A["App Launch (main.dart)"] --> B["KeyValueStorage.platform()"]
    B --> C["SplashScreen (/)"]
    C --> D["authController.restore() + onboardingStore.hasCompletedOnboarding()"]
    D -->|Authenticated| E["AppRoutes.homeForRole(role)"]
    E -->|Driver| F["/driver/dashboard"]
    E -->|Provider| G["/provider/dashboard"]
    E -->|Admin| H["/admin/dashboard"]
    D -->|Not Authenticated & Onboarding Incomplete| I["/onboarding"]
    D -->|Not Authenticated & Onboarding Complete| J["/auth/login"]
    I --> J
    I --> K["/auth/register"]
```

### How Refresh Persistence Works (Web)
1. On Web, `KeyValueStorage.platform()` reads/writes to browser `window.localStorage`.
2. `PersistentOnboardingStore` stores `bb_onboarding_completed`.
3. `LocalAuthRepository` stores registered accounts under `bb_local_accounts_v1` and the active session under `bb_local_session_v1`.
4. When you refresh the browser, `SplashScreen` runs `authController.restore()` first:
   - If a non-expired session exists in `localStorage`, you go **directly back to your dashboard**.
   - If you signed out, your created account remains in `bb_local_accounts_v1`, so **Sign In** works after refresh.

### Route Guards (`AppRouter`)
- **Public routes:** `/`, `/onboarding`, `/auth/login`, `/auth/register`.
- **Unauthenticated access** to any other route automatically redirects to `/auth/login`.
- **Role boundaries:**
  - `/provider/*` requires `UserRole.provider` or `UserRole.admin`.
  - `/admin/*` requires `UserRole.admin`.
  - Mismatches display **Access Restricted** (`_AccessDeniedScreen`).
  - Unknown routes display **Page Not Found** (`NotFoundScreen`).

---

## 4. How It Works as a User

### A. Driver Flow
1. **Onboarding & Account Creation:**
   - First-time users see 3 concise slides explaining roadside categories, permission discipline, and emergency contacts, then choose **Create Account** or **Sign In**.
   - On **Create Account**, enter Full Name, Email, Password (`8+` characters), and keep **Driver** selected.
2. **Driver Dashboard (`/driver/dashboard`):**
   - Displays a welcome hero banner with a **Request Assistance** CTA, a responsive 1/2/3-column grid of all 5 **Assistance Categories** (showing base/estimate labels), **Quick Tools** chips (`My Vehicles`, `Location & Map`, `Emergency Contacts`, `Safety Guides`, `Payments`), and a 4-tab bottom `NavigationBar` (`Home`, `Requests`, `Safety`, `Profile`).
3. **Selecting a Service & Pricing (`/driver/pricing`):**
   - Tapping a category opens `ServiceDetailsScreen` showing what is **Included**, what is **Not Included**, and the `PricingCalculator` estimate (e.g., Towing base `$80` includes `10 km`, then `+$2.50/km` beyond `10 km`, labeled `Estimate (quote required)`).
4. **Booking Assistance (`/driver/booking`):**
   - Choose category, enter vehicle, location/landmark, and problem description (`5+` chars), then tap **Review & Submit**.
   - A confirmation dialog summarizes the request before submission.
   - Duplicate active requests in the same service category are blocked with a clear error.
5. **Tracking Requests (`/driver/requests`):**
   - Lists your submitted requests with status badges (`PENDING`, `ACCEPTED`, `ENROUTE`, `INPROGRESS`, `COMPLETED`, `CANCELLED`).
   - Active requests can be cancelled by the driver.
6. **Vehicles (`/driver/vehicles`) & Profile (`/driver/profile`):**
   - Edit full name and optional phone number; add, edit, or delete vehicles (make, model, year `1950..nextYear`, uppercase plate number, optional color).
7. **Location (`/driver/location`):**
   - Explains why location is requested and provides a **Manual Location Fallback** (landmark + optional validated latitude/longitude) because native GPS/Maps API keys are not configured.
8. **Emergency Contacts (`/driver/emergency-contacts`):**
   - Add/remove private contacts (name, validated phone, optional relationship). Tapping Call opens a confirmation dialog instructing manual dialer use — no automatic calls are ever placed.
9. **Safety Guides (`/driver/guides`):**
   - Offline safety-first steps, **Do Not Attempt** warnings, and escalation guidance for Flat Tyre, Dead Battery, Overheating Warning, and Fuel Shortage.
10. **Notifications (`/driver/notifications`) & Payments (`/driver/payments`):**
    - View deduplicated in-app status notifications. Payments screen clearly explains online payments are disabled.

### B. Service Provider Flow
1. **Register as Provider:** Select **Provider** on `/auth/register`.
2. **Complete Provider Profile (`/provider/profile`):**
   - Enter business name, contact phone, service area, coverage radius (`1..200 km`), and supported service categories.
   - **Security rule:** New providers always start with `ProviderVerificationStatus.pending` and **cannot self-verify**. Only an administrator can set `verified`.
3. **Provider Dashboard (`/provider/dashboard`):**
   - Toggle availability (`Available for new requests` / `Currently unavailable`).
   - View **Eligible Open Requests** matching your supported categories (precise driver coordinates are hidden until accepted).
   - Verified providers can tap **Accept Request** (atomic single-winner check prevents double acceptance) and advance assigned jobs through `accepted -> enRoute -> inProgress -> completed`.

---

## 5. Technical Request & Data Lifecycles

### Assistance Request State Machine (`BookingRepository`)
```text
pending ──(verified provider accepts)──> accepted ──> enRoute ──> inProgress ──> completed
   │                                        │            │             │
   └────────────────(driver/provider/admin cancels)────────────────────┴──> cancelled
```
- **Ownership:** `getByIdForActor` allows only the owning `driverUserId`, `assignedProviderUserId`, or `isAdmin`.
- **Atomic Acceptance:** `acceptRequest` verifies `isProviderVerified == true`, `status == RequestStatus.pending`, and `assignedProviderId == null`. A second provider attempting to accept throws `BookingException`.
- **Audit Trail:** Every state change appends a `StatusHistoryEntry` with `status`, `timestamp`, `actorUserId`, and optional `note`.

### Tracking & ETA (`TrackingService`)
- Requires `providerConsentGranted == true` and `actingProviderUserId == request.assignedProviderUserId`.
- Allowed **only** while `request.isActive` (and not `pending`).
- Marks snapshots stale after `2 minutes` (`isStale()`).
- Computes conservative `30 km/h` straight-line ETA approximation (explicitly labeled non-live).
- Automatically clears tracking data when a request transitions to `completed` or `cancelled`.

### Security & Isolation Controls
- **No admin self-registration:** `LocalAuthRepository.register` rejects `UserRole.admin`.
- **Horizontal isolation:** `DriverRepository`, `EmergencyContactsRepository`, `BookingRepository`, and `TrackingService` enforce `actingUserId` ownership on every read/write (`OwnershipException` / `BookingException` / `StateError`).
- **Privacy-safe notifications:** `NotificationService.emit` deduplicates by `recipient|requestId|eventType|suffix` and never includes coordinates or phone numbers.
- **Production URL guard:** `ApiConfig.validate()` rejects `http://` and `localhost`/`127.0.0.1`/`10.0.2.2` when `isProduction == true`.

---

## 6. Verification, Build & Current Limitations

### Automated Checks (Verified)
- `flutter analyze`: **0 issues**
- `flutter test`: **36 passed, 0 failed** across 20 test files in `Source-Code/test/`.

### Release APK
- Built via `flutter build apk --release` and saved to `test-application2/apk/breakdown_buddy-1.0.0.apk` (`49,545,989` bytes / `47.25 MB`, signed with Flutter debug config).

### Honest Limitations Before Production
1. **No live backend or database:** Data is stored in-memory (and `window.localStorage` for auth/onboarding on Web). Deploy a backend using `database/migrations/001_initial_schema.sql` and replace `LocalAuthRepository` with Argon2/bcrypt/scrypt + OS secure storage.
2. **External integrations unconfigured:** `MAPS_API_KEY`, live routing, `PUSH_PROVIDER`, and `PAYMENT_PROVIDER` are not configured.
3. **Production signing:** Configure a release keystore in `android/app/build.gradle.kts` and update `android:label` in `AndroidManifest.xml` to `BreakdownBuddy` before store publishing.
