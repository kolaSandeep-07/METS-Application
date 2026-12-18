# METS Manual Integration Tasks — Frontend + QA

**Branch:** `feature/attendance-verification`  
**API base path:** `/api/v1`  
**Purpose:** Short, ordered worklist for the developer(s) who must finish live client integration. The backend cannot be connected to the running Flutter/React apps from this GitHub-only session; the UI code, local environment, emulator and test accounts must be exercised by the team.

## 1. Start backend and verify environment

From PowerShell:

```powershell
cd Backend
.\venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
# Confirm Backend/.env has the approved QA DATABASE_URL and a strong SECRET_KEY.
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Verify:
- `http://127.0.0.1:8000/health`
- `http://127.0.0.1:8000/health/ready`
- `http://127.0.0.1:8000/docs`
- `http://127.0.0.1:8000/openapi.json`

Use a dedicated QA database and test users. Do not run schema creation/migrations on a shared or production database without the DB owner's approval. There is no reviewed initial Alembic revision in this branch.

## 2. Base URL by client environment

- Flutter Android emulator: `http://10.0.2.2:8000/api/v1`
- Physical Android phone: `http://<developer-PC-LAN-IP>:8000/api/v1` (same Wi-Fi; backend bound to `0.0.0.0); allow port 8000 through Windows Firewall.
- Flutter web / React on same PC: `http://127.0.0.1:8000/api/v1`
- Staging/release: use the approved HTTPS API host; do not ship localhost or a developer LAN IP.

Never call unversioned app routes. Every protected call must send `Authorization: Bearer <access_token>`.

## 3. Employee Flutter app — manual tasks

Files to inspect first:
- `Employee-app/lib/screens/login_screen.dart`
- `Employee-app/lib/services/attendance_store.dart`
- `Employee-app/lib/services/visit_store.dart`
- `Employee-app/lib/screens/attendance_screen.dart`
- `Employee-app/lib/screens/new_visit_screen.dart`
- `Employee-app/lib/screens/visits_screen.dart`
- `Employee-app/lib/screens/targets_screen.dart`
- `Employee-app/lib/screens/profile_screen.dart`

Implement in this order:
1. Add a shared API client with configurable base URL, JSON headers, timeout and bearer-token injection. Persist tokens with secure storage (not plain preferences).
2. Login: `POST /auth/login`; send the login identifier and password according to the Swagger `LoginRequest`. Save `access_token`; read `user.role`; reject any role other than employee in this app. Load `GET /auth/me` or `GET /employees/me`.
3. Attendance history: `GET /attendance/my-history` (optional `month=YYYY-MM`, `skip`, `limit`). Bind response to attendance model; remove mock attendance state.
4. Attendance action: wire check-in/out to `POST /attendance/check-in` and `POST /attendance/check-out` using the exact Swagger `AttendanceActionRequest` fields. **These endpoints currently return HTTP 503 until the approved face/liveness provider is configured. Do not fake success or bypass this.**
5. Visits: `POST /visits` to create; `GET /visits` to list; `GET /visits/{id}` for detail; `PUT/PATCH /visits/{id}` to edit permitted drafts/corrections; `POST /visits/{id}/submit` to submit.
6. Evidence: upload to the exact `/visits/{id}/evidence` endpoint and use authorized evidence file endpoint. Check multipart field names and size/type restrictions in Swagger.
7. Targets/profile/salary: use current `/targets/my`, `/performance/me`, employee profile and salary-structure/assignment endpoints only after checking exact schemas in Swagger. Do not display salary as a calculated payslip; payroll calculation is not implemented.
8. Remove mock/demo fallback for release builds. Show loading, empty, error, retry and offline states; do not report a write as successful until server response confirms it.

## 4. Team Lead Flutter app — manual tasks

Files to inspect first:
- `TeamLead-app/lib/auth.dart`
- `TeamLead-app/lib/field_work.dart`
- `TeamLead-app/lib/field_work_data.dart`
- `TeamLead-app/lib/overview.dart`
- `TeamLead-app/lib/reviews.dart`
- `TeamLead-app/lib/performance.dart`
- `TeamLead-app/lib/models.dart`

Implement in this order:
1. Replace preview/demo login with `POST /auth/login`; save token securely; require `user.role == team_lead`; load `GET /auth/me`.
2. Replace team/employee demo data with the actual Team Lead roster endpoints under `/team-leads` (inspect Swagger for exact paths and response shapes).
3. Attendance dashboard: use `GET /team-leads/attendance`, `GET /team-leads/attendance-summary`, and `GET /team-leads/employees/{employee_id}/attendance-history`.
4. Reviews: `GET /approvals/pending`; then `POST /approvals/{visit_id}/approve`, `/reject`, or `/request-correction` using exact Swagger request body. Refresh list after success.
5. Visit list/detail/evidence: `GET /visits`, `GET /visits/{id}`, evidence file route; verify only assigned-team records are displayed.
6. Performance: `GET /performance/team`; display unsupported metrics as unavailable, not zero.
7. Remove demo ID, face Match button and local-only login. Face demo capture is not genuine face verification.

## 5. Admin React dashboard — manual tasks

Files:
- `Admin-Dashboard/src/App.tsx`
- `Admin-Dashboard/src/main.tsx`

1. Add environment setting such as `VITE_API_BASE_URL`; do not hardcode credentials.
2. Add shared fetch/Axios client with bearer token and normalized error handling.
3. Replace hardcoded demo employees/teams/visits with admin API responses under `/admin`, `/employees`, `/teams`, `/reports`, `/targets`, and `/payroll`. Confirm exact verbs and schemas in Swagger before wiring each screen.
4. Restrict login to `admin` role and enforce server authorization (hiding a button is not security).
5. Mark payroll screens as configuration only until company payroll policies and calculation lifecycle are delivered.
6. Verify dashboard counts against API data; no static demo values in QA build.

## 6. Cross-client test sequence

Use separate synthetic accounts for admin, Team Lead and employee:
1. Login succeeds; wrong password fails; inactive account denied.
2. Employee cannot access Team Lead/Admin routes; Team Lead cannot access another team's records; Admin access is authorized.
3. Employee profile and attendance history load from PostgreSQL.
4. Attendance check-in/out displays the real provider-blocked response (503) until biometric provider is configured. Do not mark this test as passed.
5. Employee creates, edits and submits a visit; Team Lead sees it in pending approvals.
6. Team Lead approves/rejects/requests correction; employee sees updated status.
7. Evidence upload/download respects record permissions.
8. GPS tracking start/location/stop and team live view are tested with location permission enabled.
9. Admin employee/team management and report values match database records.
10. Run backend tests and both Flutter test/analyze suites plus React production build.

## 7. Commands to run before handoff

```powershell
# Backend
cd Backend
pytest -q
python -m compileall -q app migrations

# Flutter apps (from repo root)
cd Employee-app
flutter pub get
flutter analyze
flutter test

cd ..\TeamLead-app
flutter pub get
flutter analyze
flutter test

# Admin dashboard
cd ..\Admin-Dashboard
npm ci
npm run build
```

Record the exact output and do not label a failed/skipped suite as passed.

## 8. Must remain manual / external dependencies

- Company QA PostgreSQL credentials, schema inspection and approved migration baseline.
- Real face/liveness vendor integration, enrollment, consent and privacy/security approval. Attendance remains blocked until then.
- HR-approved payroll formula, incentives, leave and statutory deduction policies.
- Production object storage, push notification credentials, HTTPS deployment and secrets.
- Running apps on emulator/physical devices, permissions, network/CORS checks and end-to-end acceptance with actual test accounts.

## Handover rule

The backend CI passed on the current handoff commit, but full application integration is not complete. Give QA the branch for API/contract testing only, and disclose the blocked attendance and incomplete payroll/biometric dependencies. Do not call this production-ready.
