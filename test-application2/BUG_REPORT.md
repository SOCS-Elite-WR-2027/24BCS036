# BreakdownBuddy — Bug Report & Resolutions

| ID | Issue | Status | Resolution |
| :--- | :--- | :--- | :--- |
| BUG-01 | Missing `INTERNET` and `POST_NOTIFICATIONS` permissions; manifest label was `breakdown_buddy` | **FIXED** | Added permissions and updated `android:label="BreakdownBuddy"` in `AndroidManifest.xml` |
| BUG-02 | `Vehicle` lacked `fuelType` and default vehicle selection | **FIXED** | Added `fuelType`, `isDefault`, and `setDefaultVehicle()` in `driver_models.dart` & `driver_screens.dart` |
| BUG-03 | `LocationScreen` lacked inline **Retry GPS** action after failure | **FIXED** | Added `Retry GPS` button on GPS error in `location_screen.dart` |
| BUG-04 | `DriverRequestsScreen` had no direct **Track Live** navigation button | **FIXED** | Added `Track Live` button on active requests in `booking_screens.dart` |
| BUG-05 | `SosToolkitScreen` lacked live GPS fetch, configured contacts display, and duplicate SOS cooldown | **FIXED** | Added `Fetch Current GPS for SOS`, emergency contacts display, and 15-second cooldown in `sos_toolkit_screen.dart` |
| BUG-06 | No live backend server, Google Maps JS/Android SDK key, FCM server key, or Razorpay backend webhook | **OPEN (External)** | Honest `503` / disabled states retained; documented in `DEPLOYMENT_GUIDE.md` |
