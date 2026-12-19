# METS SRS-to-Repository Gap Register

**Baseline:** SRS/PRD Revision 1.1, including mandatory face authentication section 20  
**Repository:** `kolaSandeep-07/METS-Application`  
**Working branch:** `feature/attendance-verification`  
**Last reviewed:** 18 December 2026  
**Purpose:** Track evidence-backed implementation gaps before QA handover. This document is not a declaration of production readiness.

## Status definitions

- **Implemented (code evidence):** A corresponding implementation exists; it still requires integration and QA validation.
- **Partial:** Some code or prototype exists, but the SRS workflow is incomplete.
- **Blocked:** A required provider, company decision, credential or infrastructure dependency is absent.
- **Not evidenced:** The reviewed repository does not currently demonstrate the requirement. Confirm before treating it as missing.

## Executive release assessment

**Current release gate: NOT READY FOR FORMAL QA HANDOVER.**

The backend has a meaningful FastAPI foundation and automated tests. However, the employee, Team Lead and Admin frontends explicitly describe themselves as prototypes or use local/sample state. Attendance is intentionally fail-closed because no genuine face recognition and liveness provider is configured. There is no reviewed Alembic baseline/migration in the repository. Production object storage and push credentials are not configured.

## Requirement traceability

| SRS area | Repository evidence | Status | Required completion / QA evidence |
|---|---|---|---|
| 5.1 Authentication and RBAC | FastAPI auth routes, JWT security and role dependencies; Employee login accepts any non-empty credentials; Team Lead and Admin READMEs describe demo login | Partial | Connect all three apps to real login/refresh/logout; verify password reset, session revocation, role routing and record-level authorization |
| 5.2 Employee and team management | Employee, Team Lead and Admin routers/models exist | Partial | Verify lifecycle, team assignment, reporting history, deactivation, pagination and scoped access from each portal |
| 5.3 Attendance | Backend attendance endpoints exist but call the fail-closed face-provider gate; Employee app currently has local in-memory attendance store | Blocked | Replace local success path with authenticated server calls; complete fresh face verification for both actions; verify duration, schedules, corrections, leave and exceptions |
| 5.4 GPS tracking | GPS tracking router/models and validation/idempotency tests exist | Partial | Validate Android background behavior, session boundaries, accuracy, offline queue/replay, retention and authorized live/history views |
| 5.5 Field visits and evidence | Visit/evidence routers and models exist; backend README says private local development storage | Partial | Connect app capture and multipart uploads; configure private object storage, signed access, ownership validation, duplicate handling and retention |
| 5.6 Visit approvals | Approval routes and audit-related code/tests exist | Partial | Wire Team Lead review UI; verify assigned-team scope, state transitions, reasons, correction/resubmission, immutable history and Admin override |
| 5.7 Targets | Target router/models exist | Partial | Confirm company target metrics/periods/weights; calculate only from approved eligible records; test changes, partial periods and reconciliation |
| 5.8 Performance | Performance router exists | Partial | Reconcile aggregates against source attendance and approved visits; verify period snapshots and employee/team scoping |
| 5.9 Payroll | Payroll router and schema validation tests exist; backend README says calculations must remain disabled until approved policies arrive | Blocked | Obtain HR-approved salary, incentive, attendance, leave, deduction and statutory rules; complete draft/verify/approve/pay/hold/reversal and immutable period snapshots |
| 5.10 Notifications and reports | In-app notifications, reports and export routes/tests exist; push provider not configured | Partial | Wire screens, configure FCM/APNs, verify event delivery, export permissions, PDF/Excel/CSV content and auditability |
| 8.1 Admin dashboard | Admin README explicitly identifies a React prototype using sample data and no production API | Partial | Replace fixtures with authenticated API queries/mutations; implement loading/error/empty states and permission-aware actions |
| 8.2 Team Lead app | Team Lead README documents local sample data, simulated face match, local shift/visit state and no server uploads | Partial | Replace local state with API client; implement secure login, team scope, attendance/GPS, visit review, performance and recommendation workflows |
| 8.3 Employee app | Employee app contains mock data and local AttendanceStore/VisitStore; login TODO accepts any password | Partial | Integrate login, profile, face enrollment/verification, attendance, GPS, visits, targets, notifications and salary APIs |
| 10 Database and migrations | SQLAlchemy models exist; migrations directory contains only a placeholder; README intentionally forbids fabricated baseline | Blocked | Inspect target PostgreSQL schema; reconcile models, generate and review migrations, indexes, constraints, timestamps and retention behavior |
| 12 Security/privacy/reliability | JWT/RBAC, audit middleware, image validation and fail-closed face-provider contract exist | Partial | Complete security review, HTTPS/secrets, rate limits, record-level access tests, backup/restore, monitoring, privacy notice/consent, retention and incident plan |
| 13 Non-functional requirements | CI compiles backend and runs automated tests | Partial | Agree performance/availability targets; run load, device, compatibility, accessibility, offline and recovery tests |
| 20 Face attendance | Face provider deliberately returns 503; enrollment/challenge/verify/face attendance routes are not operational; demo capture explicitly performs no matching/liveness and discards the image | Blocked — critical | Select and approve provider; implement secure enrollment, nonce-bound fresh liveness/match, verification attempt audit, one-use action-bound challenges, failure/exception workflow, deletion and privacy review |

## Confirmed face-authentication safeguards

- `get_face_provider()` fails with HTTP 503 until a real provider is configured.
- Legacy `POST /attendance/check-in` and `POST /attendance/check-out` call that provider gate before attendance writes.
- The face demo capture endpoint validates a JPEG/PNG/WEBP upload in memory and discards it. It does not match a face, perform liveness, persist the image or create attendance.
- The Employee face-check screen is explicitly labelled demo-only and no longer lets a user manually choose “Match” or “No match”.
- **Client safeguard added in this branch:** the Employee home/check-in UI no longer creates local attendance success; it tells the user that check-in/check-out remain blocked until live server-side face matching and liveness are configured. The old in-memory store/model remains prototype code and must not be treated as authoritative attendance. Replace it with the backend face-attendance flow before production.

## Mandatory company decisions / external dependencies

These are not safe for the development team to invent:

1. Face recognition/liveness provider, data residency, vendor assessment, match/liveness thresholds and fallback policy.
2. HR-approved biometric notice, consent/acknowledgment, retention, deletion, access and exception policy.
3. Android-only versus iOS first release and minimum supported OS/device versions.
4. Target metrics, weights, periods, treatment of partial periods and cancellations.
5. GPS tracking window, interval, precision, retention, geofence policy and offline late-arrival window.
6. Whether Team Lead approval is final or Admin approval is also required.
7. Salary components, incentive slabs/caps, attendance and leave rules, deductions, rounding, payroll dates and statutory treatment.
8. Single-company versus multi-company tenancy and ownership boundaries.
9. Production API/database/storage/FCM environments and credentials.

## QA handover exit criteria

Do not mark ready until all applicable items have evidence attached:

- [ ] SRS requirements mapped to implementation, test case and result.
- [ ] PostgreSQL schema reconciled and reviewed migrations applied to a clean QA database.
- [ ] All three portals use real authentication and the same backend contracts.
- [ ] Role and record-level authorization tests pass for Admin, Team Lead and Employee.
- [ ] Face enrollment, fresh check-in verification and separate fresh check-out verification pass with liveness.
- [ ] Gallery uploads, replay, expired/reused challenge, wrong employee, provider outage and failed liveness are rejected without attendance writes.
- [ ] Authorized attendance exceptions require reasons and are auditable.
- [ ] GPS tracking, offline synchronization, duplicate protection and retention are verified on supported devices.
- [ ] Visit evidence is stored privately and approval/target calculations reconcile to source records.
- [ ] Payroll test vectors are signed off by HR and calculations are reproducible.
- [ ] Notifications and report exports are verified with role restrictions.
- [ ] Security, backup/restore, performance and regression test reports are attached.
- [ ] Known issues, deployment runbook, configuration inventory and QA test accounts are handed over securely.

## Immediate implementation sequence

1. Preserve fail-closed attendance and add regression tests for the legacy check-in/check-out routes.
2. Remove/disable the Employee prototype's local attendance success path so it cannot misrepresent an attendance record.
3. Build the authenticated Employee API client and wire profile/attendance read flows before write flows.
4. Select the real face provider and implement enrollment/challenge/verification/attempt auditing; do not substitute a simulated pass.
5. Integrate Team Lead and Admin portals against the same versioned API contracts.
6. Reconcile database migrations and infrastructure after the target QA database/schema is made available.
7. Run the complete acceptance suite and publish a QA handover package.

**Rule:** A UI screen, API route, passing unit test or demo capture is not sufficient evidence that the end-to-end SRS workflow is complete.
