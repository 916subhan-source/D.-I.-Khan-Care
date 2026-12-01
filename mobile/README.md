# D.I. Khan Care — Flutter Mobile App (Dart)

Separate native mobile application written in **Dart / Flutter**, sharing the live FastAPI backend at `https://dikhancare.io/api/v1` with the React web frontend (`../frontend/`).

## Architecture Overview
- **Web Frontend (`../frontend/`):** React + TypeScript + Vite (`https://dikhancare.io`)
- **Mobile App (`mobile/`):** Flutter + Dart (`io.dikhancare.app`)
- **Shared REST Backend (`../backend/`):** Python FastAPI + PostgreSQL/SQLite + Redis

## Included Mobile Features
1. **Doctors Directory & Booking (`lib/screens/doctors_screen.dart`):**
   - Search by doctor, specialty, clinic, or sub-region
   - Filter by specialty chips & view PMDC verification, fee (`Rs.`), and next available slot
   - 2-step OTP booking flow with instant digital token slip generation
2. **Track Appointment & Live Queue (`lib/screens/track_screen.dart`):**
   - Lookup appointment slip status by phone or slip number
   - Live clinic waiting room queue status
3. **Clinic Staff Portal (`lib/screens/staff_portal_screen.dart`):**
   - Doctor, Assistant & Admin sign-in using shared JWT auth
   - Manage clinic queue actions (`Approve`, `Mark Paid`, `Complete`)

## Building for Google Play Store
GitHub Actions (`.github/workflows/build-apk.yml`) automatically runs `flutter test`, `flutter analyze`, and compiles:
- **Play Store Bundle (`.aab`):** `flutter build appbundle --release`
- **Direct Install APK (`.apk`):** `flutter build apk --release`
