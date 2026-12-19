# FieldForce Team Lead App

Flutter client for the METS Team Lead role.

## Run locally

Open this folder in VS Code (the folder containing `pubspec.yaml`) and run:

```powershell
flutter pub get
dart format lib
flutter analyze
flutter test
flutter run -d chrome
```

The default API URL is `http://127.0.0.1:8000/api/v1`. Start the FastAPI backend and PostgreSQL database before signing in.

For Android device testing, use the development computer's LAN IP:

```powershell
flutter run --dart-define=API_BASE_URL=http://YOUR-LAN-IP:8000/api/v1
```

## Authentication

Sign in with the registered Team Lead work email and password. The app calls `POST /api/v1/auth/login`, verifies that the returned account role is `team_lead`, and stores the JWT using Flutter Secure Storage. Employee and administrator accounts are rejected by the Team Lead client.

The former simulated face-match buttons are not used to authorize access. Face matching and liveness must be provided by a real backend verification provider before being treated as verified.

## Connected backend features

- Current session identity
- Assigned employee roster
- Team attendance records and summary
- Team visit history
- Approve, reject and request correction for submitted visits
- Team performance and target achievement
- Secure token removal on logout

## Backend-dependent features

The current backend does not provide a Team Lead personal check-in/check-out endpoint, a live GPS map feed, evidence image download URLs in visit history, a complete employee attendance history UI, an attendance approval UI, or Team Lead payroll recommendation submission. Those screens/actions are not represented as completed integrations. See [INTEGRATION_STATUS.md](INTEGRATION_STATUS.md) for endpoint details and current limitations.

## Prototype reference

- [Backend API handoff](docs/README-backend-handoff.md)
- [Team Lead prototype](docs/Prototype-of-team-lead-app.pdf)
- [Android debug APK releases](https://github.com/Venky8097/Fieldforce-teamlead/releases)
