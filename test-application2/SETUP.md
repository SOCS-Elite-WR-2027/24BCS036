# BreakdownBuddy — Reproducible Setup Guide

## Verified Toolchain (Phase 02)

| Tool | Verified Version / Status | Notes |
| :--- | :--- | :--- |
| Git | `2.56.1.windows.2` | Ready |
| Flutter | `3.50.4` (channel `stable`) | At `C:\Users\acer\OneDrive\Desktop\sdk\flutter` |
| Dart | `3.14.4` | Bundled with Flutter |
| Node.js / npm | `v26.15.1` / `11.21.3` | Available if needed later |
| Python | `3.14.11` | Used by `update_changelog.py` |
| Java (JDK) | `17.0.21.1` (Temurin) | On `PATH`; `JAVA_HOME` not yet set |
| Android SDK | `36.0.0` at `C:\Users\acer\AppData\Local\Android\sdk` | `cmdline-tools` missing; licenses not accepted |
| ADB | `1.0.41` (`37.0.3-16887417`) | 0 devices/emulators attached |
| Chrome | `159.0.8154.113` | Ready for web preview (`-d chrome`) |
| Visual Studio C++ | Not installed | Only needed for Windows desktop builds |

## New Developer Setup

1. Clone the repository:
   ```powershell
   git clone https://github.com/SOCS-Elite-WR-2027/24BCS036.git
   cd 24BCS036\test-application2
   ```
2. Verify Flutter and connected targets:
   ```powershell
   flutter doctor -v
   ```
3. To enable Android APK/AAB builds on this machine:
   - Install **Android SDK Command-line Tools (latest)** via Android Studio SDK Manager.
   - Set `ANDROID_HOME` to `C:\Users\<user>\AppData\Local\Android\Sdk` and `JAVA_HOME` to your JDK 17 directory.
   - Accept SDK licenses: `flutter doctor --android-licenses`.
4. Copy `.env.example` to `.env` if configuring external services later (never commit `.env`).
5. Once `Source-Code/pubspec.yaml` is scaffolded:
   ```powershell
   cd Source-Code
   flutter pub get
   flutter analyze
   flutter test
   flutter run -d chrome --web-port=8080
   ```
   For Android device/emulator: `flutter run` (requires an attached device or started emulator).
