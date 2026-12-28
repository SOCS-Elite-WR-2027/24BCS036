# BreakdownBuddy — Deployment Guide

## Prerequisites
1. Provision a backend API server implementing `API_CONTRACTS.md` and apply `database/migrations/001_initial_schema.sql` with verified backups.
2. Set environment variables (never commit `.env` or secret keys):
   - `API_BASE_URL` (HTTPS production endpoint, never localhost)
   - `MAPS_PROVIDER`, `MAPS_API_KEY`
   - `PUSH_PROVIDER`, `PUSH_PROJECT_ID`
   - `PAYMENT_PROVIDER=razorpay`, `PAYMENT_PUBLIC_KEY` (keep Razorpay Secret & Webhook Secret strictly on backend)
3. Configure a release keystore in `Source-Code/android/app/build.gradle.kts` before Play Store upload.

## Build & Verify
```powershell
cd test-application2\Source-Code
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
