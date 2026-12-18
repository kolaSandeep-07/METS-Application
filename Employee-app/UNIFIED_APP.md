# Unified FieldForce Mobile App

The release APK is built from **Employee-app/**. It contains both Employee and Team Lead experiences behind one sign-in screen.

## Role-based navigation

1. The user enters their registered Employee ID, mobile number, or work email and password.
2. The app sends credentials to the shared FastAPI endpoint `POST /api/v1/auth/login`.
3. The app reads the authenticated role returned by the backend.
4. `employee` opens the Employee flow.
5. `team_lead` opens the Team Lead dashboard.
6. Unsupported roles are not admitted to the mobile app.

The JWT is stored in the shared secure-storage key `access_token`. Both Employee API calls and Team Lead API calls use that same session. Logout clears the shared session.

## Source layout

- `Employee-app/lib/screens/`: shared sign-in and Employee experience.
- `Employee-app/lib/team_lead/`: Team Lead dashboard, review, team, performance, model and API modules embedded in the same Flutter application.
- `Backend/`: shared FastAPI backend.
- `TeamLead-app/`: retained as the previous standalone source/reference folder; it is **not** the release APK build target.

## Run and build the unified app

From the repository root:

```powershell
cd Employee-app
flutter pub get
flutter analyze
flutter test
flutter run
```

Build the single Android APK:

```powershell
flutter build apk --release
```

APK output:

```
build/app/outputs/flutter-apk/app-release.apk
```

For a physical Android device, configure the backend URL using the reachable HTTPS/API host, for example:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://YOUR_API_HOST/api/v1
```

Do not ship a production APK with the localhost development URL. Employee face matching/liveness and Team Lead attendance/GPS capabilities remain subject to the actual backend providers/endpoints being configured; the role-based login itself does not substitute for those controls.
