# Team Lead Personal Attendance — Setup and QA

## Scope

The unified Flutter application remains `Employee-app/`. Employee and Team Lead accounts use the same login screen and are routed by the server role. The Admin Dashboard remains a separate web application.

Team Lead personal attendance is stored separately in `team_lead_attendance`; it does not create fake EmployeeProfile rows or mix Team Lead attendance into employee attendance. The table stores check-in/check-out timestamps, GPS coordinates, verification flags and review metadata.

## Important verification gate

The face provider in `app/core/face_verification.py` intentionally returns HTTP 503 until a vetted server-side face matching AND liveness provider is configured. The Team Lead write endpoints therefore fail closed and do not create attendance records yet. Camera capture, a client-side match flag, or the legacy TeamLead-app simulated match is not valid verification.

A real provider integration, consented reference enrollment, encrypted template lifecycle, challenge-bound liveness, and device testing are still required before check-in/check-out can be enabled for either role.

## Database setup — existing database

1. Stop the backend.
2. Take a PostgreSQL backup using pgAdmin or `pg_dump`.
3. Confirm `Backend/.env` points to the intended QA database, not production or a shared database.
4. In pgAdmin Query Tool, open `Backend/database/2026_12_19_team_lead_personal_attendance.sql` and execute it against the QA database.
5. Verify the new table exists:

   ```sql
   SELECT table_name
   FROM information_schema.tables
   WHERE table_schema = 'public'
     AND table_name = 'team_lead_attendance';

   SELECT column_name, data_type
   FROM information_schema.columns
   WHERE table_schema = 'public'
     AND table_name = 'team_lead_attendance'
   ORDER BY ordinal_position;
   ```

6. Do not run `create_tables.py` against an existing/shared database. It is only for a fresh isolated database.

## Database setup — fresh isolated QA database

1. Create a new empty PostgreSQL database.
2. Configure its connection string in `Backend/.env`.
3. From the `Backend` directory, activate the project's virtual environment and run:

   ```powershell
   python create_tables.py
   ```

4. Confirm `team_lead_attendance` exists in pgAdmin.

## Backend startup and API checks

From `Backend`:

```powershell
python -m compileall app
pytest -q
uvicorn app.main:app --reload --host 0.0.0.0
```

Open `http://127.0.0.1:8000/docs`. Confirm the Team Lead Personal Attendance group contains:

- `GET /api/v1/team-leads/attendance/me`
- `GET /api/v1/team-leads/attendance/me/today`
- `POST /api/v1/team-leads/attendance/me/check-in`
- `POST /api/v1/team-leads/attendance/me/check-out`

Expected until a real face/liveness provider is configured:
- GET history/today returns the Team Lead's own records (empty if none exist).
- POST check-in/check-out returns HTTP 503.
- No attendance row is created by a failed verification attempt.

## Manual QA checklist

- Sign in to the single Flutter app with an Employee account; verify Employee home appears.
- Sign out and sign in with a Team Lead account; verify Team Lead home appears.
- Verify the Team Lead's attendance history is scoped to their own profile.
- Verify a Team Lead token cannot read another Team Lead's attendance.
- Verify Employee tokens cannot access Team Lead personal attendance endpoints.
- Verify invalid image types and images over 5 MB are rejected.
- Verify check-in/check-out remain blocked with HTTP 503 while the provider is unconfigured.
- Verify no row is created after a blocked attempt.
- After provider configuration, test face match, liveness, GPS, duplicate check-in, checkout-before-checkin, duplicate checkout, timezone/day boundary, and device/network failure on physical Android devices.

## Current limitations / handover

- This change adds the Team Lead-specific table and API contract; it does not configure a biometric provider.
- The unified Employee-app now includes a Team Lead personal attendance screen, camera selfie capture, GPS capture and API calls. Check-in/check-out remain blocked by the backend until the real provider is integrated.
- GPS coordinates are captured by the API contract, but device-side location acquisition and provider-backed biometric verification must be validated on Android.
- Admin approval/reporting for Team Lead attendance is a separate follow-up if company policy requires it.
