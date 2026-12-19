# METS Testing Handoff — Release Candidate

**Branch:** `feature/attendance-verification`  
**Status:** QA handoff candidate; not production-approved.  
**Purpose:** Give the testing team a controlled build to validate and report defects.

## Scope
METS includes the FastAPI backend, Employee Flutter app, Team Lead Flutter app, and Admin React dashboard. The API namespace is canonicalized under `/api/v1`. The root, `/health`, and `/health/ready` probes remain outside that namespace.

## Before testing
1. Check out and pull `feature/attendance-verification`.
2. Configure a local `.env` using the team's approved test database URL and a strong test-only secret. Never share or commit secrets.
3. Start PostgreSQL and confirm the configured database is reachable.
4. From `Backend`, install `requirements.txt`, then run the approved database migration process. Do not point QA at production data.
5. Start the API with `uvicorn app.main:app --reload`.
6. Open `/docs`; verify application routes appear under `/api/v1` only. Check `/health` and `/health/ready`.

## QA checklist
- Authentication: valid/invalid login, token expiry, role restrictions, unauthorized requests.
- Admin: employee/team creation, role assignment, and access boundaries.
- Employee: profile, attendance check-in/out, location permission handling, visit creation, evidence upload, offline/retry behavior.
- Team Lead: team roster, attendance visibility, visit/approval workflows, and record-level access restrictions.
- Admin dashboard: verify each displayed value against API responses; flag any demo/static data.
- Payroll: verify only with test fixtures and company-approved salary/incentive/deduction rules.
- Audit: confirm sensitive actions are recorded without passwords, tokens, or request-body personal data.
- Regression: test pagination, validation errors, duplicate submissions, and cross-role access.

## Known limitations — do not treat these as passed
- Full end-to-end integration across all three frontends has not been verified.
- Some frontend screens/stores still use prototype or mock data; verify each screen against live API responses.
- Face demo capture is not genuine face matching or liveness detection. Do not use it as biometric attendance verification or for real attendance decisions.
- Payroll calculation/approval/payment behavior is incomplete and requires approved company policy.
- Database migration history and a clean-database upgrade have not been verified for this handoff.
- Backend CI previously reported 50 passing tests and one failing API-route test because it expected the legacy duplicate routes. That test was updated to assert versioned routes only and reject duplicates; the CI result for the updated commit must be checked before sign-off.
- No company-hosted database credentials, production secrets, or deployment configuration are included.

## QA exit criteria
QA should record pass/fail, environment, test account role, steps, expected result, actual result, and evidence for each case. Block release approval on data leakage, cross-role access, broken attendance, or any issue affecting record integrity. Keep this candidate in test/staging only until CI passes, database migrations are validated, frontend integration is confirmed, and biometric/payroll policy gaps are resolved or explicitly accepted by the product owner.

## Handover rule
This is a testing candidate, not a production release. Use synthetic test users and data. Do not upload real employee biometric images or sensitive employee data during QA unless the company has approved the process and controls.
