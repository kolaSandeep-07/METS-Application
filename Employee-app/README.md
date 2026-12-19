# METS Employee / Market Executive App

Flutter Android-first frontend for the METS Market Executive workflow.

## Current implementation status

**Prototype — not production authentication or attendance.**

- The login screen still uses sample employee data and accepts any non-empty password. Real backend login is not wired.
- The face-check screen captures a demo selfie but does not perform face matching or liveness.
- The app does not store or upload that demo selfie for biometric verification.
- Check-in and check-out are deliberately blocked in the UI until the backend has a genuine face-matching and liveness provider. The backend also rejects legacy attendance writes while the provider is unavailable.
- Attendance, visit, target, profile and salary screens still contain sample or in-memory data. They are not authoritative company records.
- Do not use this prototype to record real employee attendance or collect biometric samples.

See [SRS-to-Repository QA Handover Gap Register](../docs/QA_HANDOVER_GAP_REGISTER.md) for the requirement-by-requirement status and handover gates.

## Run locally

From this directory, with Flutter and Android tooling installed:

```powershell
flutter --version
flutter pub get
flutter analyze
flutter test
flutter run
```

For an Android build:

```powershell
flutter build apk
```

## Main screens

- `lib/screens/login_screen.dart` — prototype login.
- `lib/screens/face_check_screen.dart` — clearly labelled demo camera capture; no biometric match.
- `lib/screens/home_screen.dart` — employee home and blocked attendance action.
- `lib/screens/check_in_screen.dart` — location preview; attendance submission remains disabled.
- `lib/screens/attendance_screen.dart` — local prototype attendance history.
- `lib/screens/new_visit_screen.dart` and `visits_screen.dart` — visit prototype.
- `lib/services/` — local stores, device helpers and sample data.

## Integration order

1. Add a shared API client and secure token/session storage.
2. Integrate real login, refresh, logout and `GET /api/v1/auth/me`.
3. Integrate enrollment and the approved live face/liveness provider.
4. Integrate face-bound check-in and fresh face-bound check-out. Never enable local attendance success or accept a client-supplied match flag.
5. Integrate GPS session/location upload, visit/evidence submission, targets, attendance history, notifications and salary statements.
6. Add API error, offline queue, retry and idempotency handling; verify all workflows against the QA environment.

Production attendance must remain fail-closed if the camera, provider, liveness check or network is unavailable. Follow the organization's approved exception policy rather than bypassing verification.
