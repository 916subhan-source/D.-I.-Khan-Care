# D.I. Khan Care — 3 Native Flutter Mobile Apps (Dart)

Separate native mobile codebase written in **Dart / Flutter**, sharing the live FastAPI backend at `https://dikhancare.io/api/v1` with the React web frontend (`../frontend/`).

## 3 Separate Google Play Store Builds (`APP_ROLE`)
One Dart codebase compiles into 3 distinct Play Store applications via `--dart-define=APP_ROLE=<role>`:

1. **D.I. Khan Care (`io.dikhancare.app`) — `APP_ROLE=patient`**
   - Browse PMDC-verified specialists, search/filter, Google Maps clinic directions
   - 2-step OTP booking flow with instant digital token slip
   - Track appointment slip & view live waiting room queue
2. **Doctor App (`io.dikhancare.doctor`) — `APP_ROLE=doctor`**
   - Dedicated PMDC Doctor login (`lib/screens/doctor_app_screen.dart`)
   - Live patient queue management (`Mark Paid`, `Complete`, `Late`, `Restore`)
   - Clinic earnings & slot analytics (`GET /doctor/analytics`)
3. **Assistant App (`io.dikhancare.assistant`) — `APP_ROLE=assistant`**
   - Dedicated Reception Assistant / Admin login (`lib/screens/assistant_app_screen.dart`)
   - Reception approval queue (`Approve`, `Reject`, `Mark Paid`, `Complete`)
   - Walk-In POS token booking desk (`POST /assistant/pos/book`)

## Building for Google Play Store
GitHub Actions (`.github/workflows/build-apk.yml`) builds all 3 `.aab` bundles and `.apk` installers in parallel:
- `flutter build appbundle --release --dart-define=APP_ROLE=patient` (`DIK Care`, `io.dikhancare.app`)
- `flutter build appbundle --release --dart-define=APP_ROLE=doctor` (`DIK Doctor`, `io.dikhancare.doctor`)
- `flutter build appbundle --release --dart-define=APP_ROLE=assistant` (`DIK Assist`, `io.dikhancare.assistant`)

## Play Console Compliance URLs
- Privacy Policy: `https://dikhancare.io/privacy-policy`
- Account & Data Deletion: `https://dikhancare.io/delete-account`
- Terms of Service: `https://dikhancare.io/terms`
