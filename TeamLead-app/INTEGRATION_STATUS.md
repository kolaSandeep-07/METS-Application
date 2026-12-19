# Team Lead App API Integration Status

The Team Lead Flutter client is being connected to the existing METS API. All endpoints below use the `/api/v1` prefix.

## Implemented in the Flutter client

- Work-email/password login through `POST /auth/login`.
- Role validation: only accounts with `role = team_lead` enter the Team Lead app.
- JWT stored using Flutter Secure Storage; authenticated requests send a Bearer token.
- Session identity through `GET /auth/me`.
- Assigned employee roster through `GET /team-leads/me/employees`.
- Team attendance records and summary through `GET /team-leads/attendance` and `GET /team-leads/attendance-summary`.
- Team leave requests through `GET /leaves/team-requests`; approved leave covering today is distinguished from absence in the roster.
- Team visit history through `GET /visit-history/team`.
- Visit approval, rejection and correction through:
  - `POST /approvals/{visit_id}/approve`
  - `POST /approvals/{visit_id}/reject`
  - `POST /approvals/{visit_id}/request-correction`
- Team target/performance records through `GET /performance/team`.
- Employee detail uses the returned employee, visit, target and current attendance data.
- Logout clears the stored Team Lead token.

## Intentionally not represented as completed

- Face matching and liveness: the login screen now uses backend credentials and role validation. The old simulated face-match flow is not used to authorize login.
- Team Lead personal check-in/check-out: no Team Lead personal attendance endpoint is currently exposed by the backend. Local-only attendance controls have been removed from the integrated dashboard.
- Live GPS map: the current Team Lead API does not expose a live location feed. The map screen now explains that instead of showing fabricated pins.
- Evidence image viewing: visit history returns evidence counts, not downloadable image URLs. The app displays evidence metadata only.
- Team attendance approvals: pending attendance records are shown on My Team; Team Leads can approve or reject with a required reason. The backend scopes actions to the assigned active team. A dedicated date-filtered history view remains to be wired.
- Attendance approvals: the backend review endpoint exists, but a dedicated approval workflow UI remains to be wired.
- Payroll performance verification: the Home and Profile payroll shortcuts open a live verification queue backed by `GET /api/v1/payroll/team/pending`; verification uses `POST /api/v1/payroll/records/{record_id}/verify`. The backend restricts records to the Team Lead's assigned active team. Admin approval and payment remain Admin-only.
- Team name/territory profile fields: `/auth/me` returns identity and role only; the Team Lead API does not currently provide a combined Team Lead profile response.

## Local verification

From the repository root:

```powershell
cd TeamLead-app
flutter pub get
dart format lib
flutter analyze
flutter test
flutter run -d chrome
```

The default API URL is `http://127.0.0.1:8000/api/v1`. For an Android device, override it with the development machine's LAN address:

```powershell
flutter run --dart-define=API_BASE_URL=http://YOUR-LAN-IP:8000/api/v1
```

Test with a real active Team Lead account and a team assigned to that Team Lead. Do not use the old demo ID or simulated face-match buttons.


## Payroll update

Team Lead verification confirms the attendance/performance snapshot for their own team. It does not approve payroll or record payment. Verify team isolation and that a second verification is rejected during QA.
