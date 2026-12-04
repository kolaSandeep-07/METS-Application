# FieldForce Team Lead

## Handoff files

- [Backend API handoff](docs/README-backend-handoff.md)
- [Team Lead prototype](docs/Prototype-of-team-lead-app.pdf)
- [Android debug APK releases](https://github.com/Venky8097/Fieldforce-teamlead/releases)


A Flutter and Dart frontend based on all 23 states in the Team Lead prototype PDF. The project includes Android and web runners and uses Flutter Material widgets.

## 1. Open and run on Windows

1. Extract the ZIP.
2. Open the **fieldforce_team_lead** folder in VS Code. Select the folder that contains **pubspec.yaml**.
3. Open a new VS Code terminal in that folder and run:

```powershell
flutter --version
flutter pub get
flutter run -d chrome
```

Use Flutter **3.50.1 or later** and Dart **3.14 or later** in the same major version. If an existing terminal does not recognise `flutter`, close it and open a new one.

**Sign in** with any test Team Lead ID, such as `TL-DEMO-001`. Leave the password blank or enter test text. Select **Continue to face check**. Choose **Match** or **No match** to simulate the verification result. The backend team will define real Team Lead IDs and passwords.

For an Android device or emulator, install and configure the Android SDK first. Then run `flutter doctor`, `flutter devices`, and `flutter run -d <device-id>`. The included Android runner can also build an APK with `flutter build apk` after the Android toolchain is ready. For web deployment, run `flutter build web` to generate `build/web`.

## 2. Project files and code flow

| File | What it does |
| --- | --- |
| lib/main.dart | Entry point, Material theme hookup, app-width constraint, session lifetime and five-tab Team Lead navigation. |
| lib/models.dart | Employee, attendance, visit, evidence and payroll models. Contains the fixtures, validation rules and state changes. |
| lib/auth.dart | Sign-in form, password visibility, simulated match, failure and retry. |
| lib/face_camera.dart | Live camera preview, selfie capture, retake and camera error handling. |
| lib/overview.dart | Dashboard, team filters, map, employee detail, profile and logout. |
| lib/reviews.dart | Review status tabs, visit details, evidence previews, correction/rejection/escalation forms and audit outcomes. |
| lib/performance.dart | December team targets, November performance, payroll recommendation form and confirmation. |
| lib/ui.dart | Colors, theme, buttons, cards, status chips, progress bars and schematic maps. |
| test/workflows_test.dart | Progression and state checks for the main prototype flows. |
| android/, web/ | Generated platform entry points. UI and workflow changes belong in lib/. |

`main()` starts `FieldForceApp`. The app creates one `FieldForceData` instance, which keeps sample data for the current app session. A successful face match opens `TeamLeadShell`. The shell listens to the data model and updates list counts, review status, and target or payroll progress after local actions.

## 3. Screen-to-code mapping

| PDF page | Screen or state | Open it from |
| --- | --- | --- |
| 1 | Login | App start |
| 2 | Face verification | Continue to face check |
| 3 | Face matched, role confirmed | Match |
| 4 | Face not matched | No match |
| 5 | Home | Open Team Lead app |
| 6 | My team | Team tab |
| 7 | Team map | Home → Team map or My team → Map |
| 8 | Employee detail | My team → Ravi Kumar |
| 9 | Pending reviews | Reviews tab or Home → Review 5 pending visits |
| 10 | Review a visit | Reviews → Lakshmi Agencies |
| 11 | Approved with audit history | Open an eligible pending visit → Approve |
| 12 | Request correction | Open a pending visit → Request correction |
| 13 | Correction requested | Select a reason, add details, and send back |
| 14 | Reject a visit | Open a pending visit → Reject |
| 15 | Rejected | Select a reason, add details, and reject |
| 16 | Suspicious visit | Home or Reviews → New Bharat Traders |
| 17 | Escalate to Admin | Suspicious visit → Escalate to Admin |
| 18 | Escalated | Select a reason, add details, and send |
| 19 | Team targets | Performance tab or Home → Targets |
| 20 | Monthly performance | Team targets → Verify monthly performance, or Home → Payroll |
| 21 | Verify and recommend | Monthly performance → Ravi Kumar |
| 22 | Recommendation submitted | Submit recommendation |
| 23 | Profile | Profile tab |

Each pending visit accepts one local decision. Use separate pending visits for different outcomes, or restart the app to reset the sample data. Only the suspicious visit has the Escalate action. Select **Hold for review** or **Recommend with a change** to see the payroll remarks validation. After submission, the recommendation can be reopened in read-only form.

## 4. Team Lead field work

1. After the login face check, open **Home**. In **My field work**, select **Check in**.
2. Start the camera, capture a selfie, and select **Simulate match**. Capture a fresh GPS location and confirm check-in.
3. Use **Attendance & GPS** to view the most recent live location. Tracking runs during an active shift while the signed-in app is in the foreground. Complete the same evidence steps to check out.
4. In **My visits**, select **Add field visit**. Enter the outlet, purpose, and visit details. Capture a selfie and GPS location, then save.
5. **Profile** links to **My attendance report** and **Employee attendance history**. The Team Lead report shows recorded shifts and worked time. Employee history uses the sample roster, since the frontend has no employee attendance feed.

On Chrome, camera and location access require localhost or HTTPS and browser permission. Team Lead shift and visit details stay in the current browser profile and origin or Android app. Visit selfies are viewable during the current session. The face match is simulated and the app has no server upload.

## 5. Frontend data and integration points

- The face-check page can capture a real selfie for a local preview. Identity matching, employee visit evidence, employee map locations and audit events use sample data.
- Visit actions, audit history and payroll recommendations live in memory. Refreshing or closing the app resets them. There are no external notifications, uploads, databases or payroll transactions.
- Update the fixtures in `models.dart` to change employees, visits and their default statuses. Put any future API integration behind the state and validation methods in `FieldForceData` so the screens stay focused on presentation.
- The prototype opens the sample Team Lead account for frontend testing.

## 6. Verify after making changes

```powershell
dart format lib test
flutter analyze
flutter test
flutter build web
```
