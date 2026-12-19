# METS Backend – QA Handover Notes

Date: 18 December 2026
Branch: `feature/attendance-verification`

## 1. Verification baseline

- Local automated test run reported by the developer: 9 tests passed.
- Python compilation check reported by the developer: passed.
- GitHub Actions Backend CI was reported as successful.
- These checks are a baseline, not a substitute for endpoint-by-endpoint integration testing against PostgreSQL and all three frontends.

## 2. Backend setup

Run commands from the `Backend` directory.

1. Create and activate a Python virtual environment.
2. Install dependencies:

   ```powershell
   python -m pip install -r requirements.txt
   python -m pip install pytest httpx
   ```

3. Create a PostgreSQL database in PostgreSQL/pgAdmin, for example `mets_db`.
4. Create `Backend/.env` locally. Do not commit this file:

   ```env
   DATABASE_URL=postgresql+psycopg://<db_user>:<db_password>@localhost:5432/mets_db
   SECRET_KEY=<generate-a-long-random-secret>
   ```

   Replace placeholders with the testing environment's own credentials. Never share production credentials in tickets, chat, screenshots, or Git.

5. From the `Backend` directory, create tables:

   ```powershell
   python create_tables.py
   ```

6. Start the API:

   ```powershell
   uvicorn app.main:app --reload
   ```

7. Open Swagger at `http://127.0.0.1:8000/docs` and health check at `http://127.0.0.1:8000/health`.

## 3. Database notes and cautions

- The application reads `DATABASE_URL` from `.env` and uses SQLAlchemy models.
- `create_tables.py` calls SQLAlchemy `Base.metadata.create_all`. It can create missing tables, but it is **not a schema migration system** and does not reliably alter existing tables when models change.
- Use a fresh, dedicated QA database for initial setup. If an existing database needs schema changes, review and apply a controlled migration; do not drop or reset shared data.
- Confirm all expected tables exist and seed test users, teams, employees, targets and related records through approved setup procedures.
- The current repository does not include a documented Alembic migration workflow. Database ownership, backup/restore, migration approvals and test data seeding must be agreed with the database owner.
- Keep real secrets and personal data out of Git and test fixtures.

## 4. Team Lead Attendance API coverage

The current source includes:
- `GET /team-leads/attendance` – paginated team attendance list, optional date filter.
- `GET /team-leads/attendance-summary` – today's team attendance counts.
- `GET /team-leads/employees/{employee_id}/attendance-history` – date-range history with pagination.
- `PATCH /team-leads/attendance/{attendance_id}/review` – approve or reject a pending attendance record.

The list/history/review queries scope records to the authenticated Team Lead's active team. QA should verify cross-team access is denied/not found, pagination and date filters work, duplicate reviews return conflict, and rejection requires a reason.

## 5. Performance API coverage and known limitations

Current endpoints:
- `GET /performance/me` – employee's active employee-assigned targets.
- `GET /performance/team` – active employees and their employee-assigned targets for the Team Lead's active team.
- `GET /performance/admin-summary` – admin counts and team-wise approved visit summary.

Known limitations that QA must not treat as defects without business-rule clarification:
- Only the `visits` metric is currently calculated, using approved field visits within each target's date range.
- Other metric types return `calculation_available: false`; achievement and percentage are null.
- Team-assigned targets are not currently included in the employee/team performance calculation.
- Confirm expected metric definitions and how team targets should be attributed before extending calculations.

## 6. Critical blocker – biometric verification

A real face recognition and liveness provider has not been configured. Face verification endpoints fail closed with HTTP 503. Regular attendance check-in/check-out are also blocked until a provider is configured. This is intentional; do not bypass it with a client-supplied `face_matched` flag or mock/manual confirmation.

Provider selection, consent, liveness, secure template handling and retention policy require business/security approval.

## 7. QA priorities

1. Configure an isolated PostgreSQL QA database and seed test accounts for admin, Team Lead and employee roles.
2. Verify authentication and role-based access for every protected endpoint.
3. Test Team Lead attendance list, summary, history and review, including cross-team isolation.
4. Test Performance responses for visits and unsupported metrics; confirm expected handling of team targets with product owners.
5. Run the full API regression suite against PostgreSQL.
6. Test Employee APK, Team Lead APK and Admin Dashboard integration against the QA API.
7. Record defects, environment versions, test data and evidence without exposing credentials or sensitive personal data.

## 8. Release / handover status

The backend has a passing reported CI baseline, but this is **not a production-ready sign-off**. Face provider integration, performance business rules, PostgreSQL migration/seed procedures and full frontend end-to-end testing remain open. Merge to `main` only after the project owner and QA team review the findings and approve the release.


## 9. Verified backend updates — 18 December 2026

- Backend API routers are now available under both the existing paths and the `/api/v1` prefix. The existing paths remain supported for compatibility.
- GPS tracking start returns the active session on a repeated start request; it does not create a second active session.
- GPS request schema tests cover coordinate bounds, non-negative accuracy/speed and timezone-aware offline timestamps.
- Payroll salary assignment overrides are validated against component-code syntax and the selected salary structure's declared components.
- The PRD-to-route mapping and remaining API contract differences are documented in `API_CONTRACT_STATUS.md`.
- GitHub Actions Backend CI passed on commit `8048d89434f2067f025b375292b079aca3117beb`: compilation succeeded and 42 tests passed. [CI run 107](https://github.com/kolaSandeep-07/METS-Application/actions/runs/50336466611).

These results verify the automated backend checks only. They do not verify PostgreSQL migrations, production object storage, live face/liveness verification, frontend integration or end-to-end behavior.


## Latest regression result — 18 December 2026

- Visit schema tests now cover exactly-one-party validation, purpose length, update payload restrictions, meaningful rejection reasons, and positive customer/retailer identifiers.
- Latest verified Backend CI: commit `ba36844dc964a56ae07d7da264c4c630b2bee4a7`, compilation passed, 48 tests passed, 2 non-failing deprecation warnings. [CI run 113](https://github.com/kolaSandeep-07/METS-Application/actions/runs/50336762874).


## 10. QA handover update — 19 December 2026

The SRS-defined payroll lifecycle has now been added:
- Salary structures support fixed/percentage earnings and deductions plus incentive components with explicit achievement eligibility and optional caps.
- Admin creates payroll periods and one-time calculation snapshots.
- Snapshots preserve salary configuration, attendance counts, approved visits, visit target values, earnings, deductions, gross and net pay.
- Team Lead verifies only assigned-team records.
- Admin approval is blocked until all generated records are verified and skipped employee exceptions are resolved.
- Admin can hold/release unpaid records, record the exact approved net amount, and reverse a payment with a reason.
- Employees can view only their own approved, paid salary statements.
- Admin can export a payroll period CSV.

New lifecycle models: `payroll_periods`, `payroll_records`, `payroll_payments`. They are registered in SQLAlchemy metadata. For a fresh isolated QA database, `python create_tables.py` creates these tables. For an existing/shared database, database owner review and an approved migration are still required; do not assume create_all upgrades a schema.

Frontend connections added:
- Admin Dashboard payroll period creation/calculation, record listing, approval, hold/release, payment and reversal actions.
- Team Lead app payroll verification queue from Home/Profile.
- Employee app salary statements from the employee-scoped API.

**Deployment remains on hold.** Testing team owns audit testing and end-to-end application testing. Follow `TESTING_HANDOVER.md` for exact setup and step-by-step test cases. No local PostgreSQL integration run or Flutter/browser test is claimed by this handover note.


## 11. Latest automated backend verification — 19 December 2026

- Branch: `feature/attendance-verification`
- GitHub Actions Backend CI: [run 50466521590](https://github.com/kolaSandeep-07/METS-Application/actions/runs/50466521590) — passed.
- Python compilation: passed.
- API route inventory: 30 routes loaded.
- Backend tests: **57 passed, 2 warnings**.

This is automated source/test verification. It does not represent a live PostgreSQL integration run, audit sign-off, device test, or application end-to-end approval.


## 12. Latest frontend automated verification — 19 December 2026

- GitHub Actions Frontend CI: [run 50466606696](https://github.com/kolaSandeep-07/METS-Application/actions/runs/50466606696) — passed.
- Admin Dashboard: production Vite build passed.
- Employee Flutter app: `flutter analyze` reported no issues; 5 widget/unit tests passed.
- Team Lead Flutter app: `flutter analyze` reported no issues; 5 widget/unit tests passed.

The frontend CI verifies static analysis, automated tests and the Admin production build. It does not replace real API-connected testing with PostgreSQL, camera/GPS testing on Android hardware, audit review, or end-to-end sign-off by the testing team.
