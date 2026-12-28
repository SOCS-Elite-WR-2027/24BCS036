# BreakdownBuddy — Project Audit

- **Audit Date:** `2026-12-28`
- **Framework:** Flutter `3.50.4` (Dart `3.14.4`, Material 3 via `package:material_ui/material_ui.dart`)
- **Targets:** Android & Web
- **Storage:** `SharedPreferences` (Android/native) and `window.localStorage` (Web) via `KeyValueStorage`
- **Backend / Database:** Reference SQL schema (`database/migrations/001_initial_schema.sql`) and typed `ApiClient` contracts; no live backend server provisioned in repository.
- **Android Manifest:** `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`, `android:label="BreakdownBuddy"`.
