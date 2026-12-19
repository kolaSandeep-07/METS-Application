# METS — QA / Testing Team Handover

**Branch:** `feature/attendance-verification`  
**Scope:** local/QA readiness only. Cloud deployment is explicitly on hold.

## 1. What is included

- FastAPI backend with `/api/v1` routes and role-based access.
- Employee Flutter app connected to login, profile, customer/retailer lookup, visit workflow, evidence upload, visit history, attendance history, targets/performance and paid salary statements.
- Team Lead Flutter app connected to login, team roster, attendance/leave data, visit review and payroll performance verification.
- React Admin dashboard connected to core admin APIs, reports, notifications, audit logs and payroll administration.
- Payroll lifecycle: salary structure/assignment, payroll period, draft calculation snapshot, Team Lead verification, Admin approval, hold/release, payment, reversal, employee statement and period CSV.

## 2. Known acceptance gates — do not mark as passed

1. **Face/liveness:** no real provider is configured. Employee attendance check-in/check-out must remain blocked and currently return HTTP 503. This is a known integration dependency, not a successful attendance test.
2. **Database migration:** no reviewed Alembic baseline exists. Use a new isolated QA database for `create_tables.py`. For an existing shared database, the database owner must review the schema and provide an approved migration; never drop or reset shared data.
3. **Business rules:** payroll supports explicitly configured salary components and incentive thresholds. Do not assume proration, leave deductions, statutory deductions, or incentive thresholds/caps unless the company has configured/approved them.
4. **Performance:** approved visits are the currently calculated metric. Other metrics are returned as unavailable. Team target attribution in the performance endpoints still needs product-owner confirmation.
5. **External services:** production S3 bucket/IAM, push provider, face/liveness provider, and cloud deployment are not part of this testing handover.
6. **Reports:** CSV export exists for the current reports and payroll periods. PDF/Excel export and a full consolidated payroll report are not yet implemented.

## 3. Backend setup — Windows PowerShell

Run from the repository root:

```powershell
cd Backend
py -m venv venv
.\venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements-dev.txt
```

Create `Backend/.env` locally (do not commit it):

```dotenv
DATABASE_URL=postgresql+psycopg://<qa_user>:<qa_password>@localhost:5432/mets_qa
SECRET_KEY=<long-random-qa-secret>
CORS_ORIGINS=http://localhost:5173
CORS_ALLOW_ORIGIN_REGEX=^https?://(localhost|127\.0\.0\.1)(:\d+)?$
```

Use a dedicated disposable QA database. For a brand-new QA database only:

```powershell
python create_tables.py
```

`create_tables.py` creates missing tables; it does not migrate or alter existing tables.

Create a QA Admin account:

```powershell
python create_admin.py
```

Create a QA Team Lead account:

```powershell
python create_team_lead.py
```

Start the API:

```powershell
uvicorn app.main:app --reload --host 0.0.0.0
```

Check:
- `http://127.0.0.1:8000/health`
- `http://127.0.0.1:8000/health/ready`
- `http://127.0.0.1:8000/docs`
- `http://127.0.0.1:8000/openapi.json`

Automated backend checks:

```powershell
python -m compileall app
pytest -q
```

## 4. Create minimum QA data

1. Sign in to Admin Dashboard with the QA Admin account.
2. Create one active Team Lead and one active team assigned to that Team Lead.
3. Create at least two active employees in the assigned team and one employee in a different team. Keep the second team for cross-team authorization tests.
4. Create customers and retailers for visit tests.
5. Create employee and team targets. For payroll incentive tests, create a `visits` target covering the payroll period.
6. Create salary structures and effective-dated salary assignments for every employee intended for payroll. A missing assignment is an explicit calculation exception.
7. Use only synthetic QA data. Do not use real employee bank details, passwords, face photos or sensitive production data.

## 5. Payroll end-to-end test

### A. Configure salary

1. Admin creates a salary structure at `POST /api/v1/payroll/salary-structures`.
2. Configure fixed/percentage earning or deduction components as required by approved test policy.
3. For an incentive, configure `component_type: incentive`, `calculation_type`, `value`, `eligibility.metric: visits`, `eligibility.minimum_achievement_percentage`, and optional `cap_amount`. The threshold must be an approved test value, not an invented production rule.
4. Admin assigns the structure using `POST /api/v1/payroll/salary-assignments`.

### B. Create and calculate a period

1. Admin creates a period using `POST /api/v1/payroll/periods` with `period_start` and `period_end`.
2. Admin calls `POST /api/v1/payroll/periods/{period_id}/calculate`.
3. Review `created_records` and `skipped`. Every skipped employee must have the missing salary assignment/structure or invalid component reference corrected.
4. Recalculate while all generated records remain unverified and unpaid. Once a record is verified, the snapshot cannot be recalculated.
5. Admin checks `GET /api/v1/payroll/periods/{period_id}/records` and reconciles the salary snapshot, attendance counts, approved visit counts, targets, earnings, deductions, gross and net pay.

### C. Team Lead verification and Admin approval

1. Team Lead opens the Payroll shortcut in the Team Lead app.
2. Confirm only records for the Team Lead's assigned active team are returned.
3. Team Lead verifies each record. Verify a different team's record ID is not accessible.
4. Admin calls `POST /api/v1/payroll/periods/{period_id}/approve`.
5. Confirm approval fails if any record is unverified or any employee calculation exception remains.

### D. Hold, payment, reversal and employee statement

1. Admin places a hold with `POST /api/v1/payroll/records/{record_id}/hold` and a reason.
2. Confirm payment is blocked while held. Release using `DELETE /api/v1/payroll/records/{record_id}/hold`.
3. Admin records the exact approved net amount using `POST /api/v1/payroll/records/{record_id}/payment`, with a unique payment reference, payment method and timezone-aware `paid_at`.
4. Confirm a duplicate payment or wrong amount is rejected.
5. Reverse a paid record using `POST /api/v1/payroll/records/{record_id}/reverse` with a reason. Confirm the original payment ledger row remains and is marked reversed.
6. Employee opens Salary Statements. Confirm only their own approved statement with a recorded payment is visible, including a reversed payment status; another employee must never be able to retrieve it. A different employee must never be able to retrieve it.
7. Admin downloads `GET /api/v1/payroll/periods/{period_id}/report.csv` and reconciles the export with the records.

## 6. API / security regression

- Login with Admin, Team Lead and Employee; verify role-specific routes return 403 for unauthorized roles.
- Verify inactive users and inactive employee/team-lead profiles cannot use existing tokens.
- Verify employee A cannot access employee B's profile, visits, evidence, attendance, or salary statements.
- Verify Team Lead A cannot read or verify Team Lead B's employees or payroll records.
- In Team Lead → My Team, approve a pending attendance record and reject another with a reason; confirm a second review returns conflict and cross-team IDs are hidden.
- Visit flow: create draft → edit draft → upload evidence → submit → Team Lead approve/reject/request correction → employee resubmit correction → inspect approval history and notification.
- Evidence: test allowed JPEG/PNG, unsupported type, oversize file, unauthorized visit, download authorization and failed DB commit cleanup.
- GPS: start twice and confirm one active session; submit valid/invalid coordinates, stale timestamps and duplicate/offline events; record unsupported idempotency behavior as a gap if observed.
- Targets: approved visits should contribute; submitted/rejected/draft visits should not. Unsupported metrics must be clearly marked unavailable.
- Notifications: list, unread count, mark one read, mark all read; verify another user cannot change the record.

## 7. Audit-log test

1. Perform representative write actions: create employee/team/target, update salary assignment, submit/review visit, create/calculate/approve payroll, place/release hold, record/reverse payment.
2. Open Admin → Audit Logs or call `GET /api/v1/audit-logs`.
3. Confirm actor, action, resource, endpoint, method, response status, timestamp and available request metadata are recorded.
4. Confirm audit logs are read-only through the API and no request body/password/token is stored in the audit row.
5. Record any missing business detail (for example payroll period/record identifiers) as an audit finding; the current middleware logs the write request metadata, not a detailed domain-event payload.

## 8. Frontend checks

### Admin Dashboard

```powershell
cd Admin-Dashboard
npm.cmd install
npm.cmd run build
npm.cmd run dev
```

Verify Admin login, dashboard summary, employees, teams, attendance/leave, GPS list, visits, targets, performance, salary structure/assignment, payroll lifecycle, reports, notifications, audit logs and logout. Check that API errors are shown instead of silently treating sample data as live.

### Employee Flutter app

```powershell
cd Employee-app
flutter pub get
dart format lib
flutter analyze
flutter test
flutter run -d chrome
```

Verify login, profile, customers/retailers, visit draft/edit/submit, photo upload, visit history, target progress, attendance history, salary statements and logout. Test camera/GPS and background behavior on a physical Android device separately. For a physical device, run `flutter run --dart-define=API_BASE_URL=http://<PC-LAN-IP>:8000/api/v1` and ensure the phone and PC are on the same trusted LAN. Attendance check-in/out are expected to remain blocked until face/liveness is configured.

### Team Lead Flutter app

```powershell
cd TeamLead-app
flutter pub get
dart format --set-exit-if-changed lib
flutter analyze
flutter test
flutter run -d chrome
```

Verify login, team roster, attendance approve/reject (rejection reason required), leave, visit approvals/rejections/corrections, performance, payroll verification, team isolation and logout. For a physical device, pass the same `API_BASE_URL` dart-define with the PC LAN IP.

## 9. Handover result template

Record each test as **Pass / Fail / Blocked / Not Run** with environment, build/commit, test account role, test data IDs, steps, actual result, expected result, evidence location and defect ID.

Testing team owns the end-to-end audit and application test execution. Deployment is not part of this handover and remains on hold.