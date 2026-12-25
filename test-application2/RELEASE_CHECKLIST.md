# BreakdownBuddy — Android Release Checklist

## Current Release Metadata
- **App name (`pubspec.yaml`):** `breakdown_buddy`
- **Android label (`AndroidManifest.xml`):** `breakdown_buddy` *(update to `BreakdownBuddy` before store release)*
- **Version:** `1.0.0+1`
- **Android permissions:** Minimal default manifest (zero location, contacts, or camera permissions requested yet).
- **Signing keys:** Kept outside Git.

## Verified Toolchain Status (from Phase 02)
- Flutter `3.50.4` (stable), Dart `3.14.4`, Java `17.0.21.1` (Temurin).
- **Blocker for release APK/AAB:** Android SDK `cmdline-tools` component is missing and Android SDK licenses are not accepted (`flutter doctor -v`).
- **Device smoke test:** 0 Android devices/emulators attached (`adb devices`).

## Release Build Commands (run once blockers are resolved)
```powershell
cd test-application2\Source-Code
flutter doctor --android-licenses
flutter build apk --release
flutter build appbundle --release
```
Do **not** commit generated `.apk` / `.aab` binaries unless explicitly required by repository policy.
