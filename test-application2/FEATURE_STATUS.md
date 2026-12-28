# BreakdownBuddy — Feature Status Matrix

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Authentication & Session Persistence | **PASS** | Local repository + `KeyValueStorage` (`localStorage` / `SharedPreferences`) |
| Android Manifest & Permissions | **PASS** | `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS` |
| GPS & Location (`geolocator` + Web) | **PASS (Unit) / NOT TESTED (Device)** | No physical Redmi Note 13 5G attached (`adb devices` = 0) |
| Google Maps Links & Directions | **PASS** | Search & Directions URLs across Location, SOS, Booking, Provider, Tracking |
| SOS Emergency Toolkit | **PASS** | Checklist, live GPS fetch, contacts display, 15s cooldown, Map link copy |
| Vehicle Management | **PASS** | Add/Edit/Delete, `fuelType`, `isDefault`, persisted across restarts |
| Provider Matching & Registration | **PASS** | Pending verification, admin verify/suspend, Haversine distance sorting |
| Booking & Request Receiver | **PASS** | Accept/Reject, atomic single-winner assignment, history, cancellation |
| Live Tracking & ETA | **PASS (In-App) / NOT TESTED (Device)** | `TrackingScreen`, staleness check (`>2m`), auto-stop on completion |
| Notifications | **PASS (In-App) / BLOCKED (Push)** | Deduplicated in-app notifications; FCM credentials not configured |
| Admin Dashboard | **PASS** | Role-guarded Verify/Suspend & live request counts |
| Razorpay Payments | **BLOCKED (External)** | Backend-verified models & receipt UI ready; live checkout disabled without server keys |
| Backend & Database | **BLOCKED (External)** | Typed `ApiClient` & SQL schema ready; no live server provisioned |
