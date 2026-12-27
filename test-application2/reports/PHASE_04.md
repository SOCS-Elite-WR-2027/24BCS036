# Phase 4 — Live Tracking

- **Status:** `COMPLETED`
- **Date:** `2026-12-27`

## Changes
- Added `TrackingScreen` (`lib/features/tracking/tracking_screen.dart`) displaying provider location freshness (`isStale()`), approximate ETA, and **View Provider on Google Maps** link.
- Wired `AppRoutes.driverTracking` and `TrackingService` in `lib/main.dart`.
- Tracking automatically stops and clears when a request is `completed` or `cancelled`.
