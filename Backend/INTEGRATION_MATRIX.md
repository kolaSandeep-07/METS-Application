# METS — cross-layer integration matrix

Reviewed against `feature/attendance-verification` on 19 December 2026. This is a source-level review, not a substitute for live PostgreSQL or device QA.

## Backend and database

| Area | Backend/API state | Database state | QA focus |
|---|---|---|---|
| Authentication/RBAC | Login, current user, password change, role/profile checks | Users, employee and Team Lead profiles | Role matrix, inactive account, token expiry and cross-role access |
| Employee/team admin | Admin employee, Team Lead and team routes | Employee/team/profile tables | Create/update/deactivate and team assignment consistency |
| Attendance/leave | Employee history, Team Lead review/history, leave requests and corrections | Attendance, leave, correction tables | Approval state, date ranges, attendance vs leave, face gate |
| GPS | Start/location/stop/live/history routes; start is idempotent | Tracking sessions and GPS locations | Duplicate/offline events, accuracy, time ordering, team scope |
| Visits/evidence | Draft/edit/submit/history/approval/evidence upload/download | Visits, evidence and approval history | Ownership, status transitions, photo validation, evidence privacy |
| Targets/performance | Employee/team targets and approved-visit calculation | Target records plus visit data | Team-target attribution and unsupported metrics |
| Payroll | Full SRS flow: configure, period, calculate, Team Lead verify, Admin approve, hold/release, payment/reversal, employee statement and CSV | Salary structures, assignments, payroll periods, records and payments | Snapshot integrity, team isolation, exception blocking, payment/reversal ledger |
| Notifications/audit | In-app inbox/read state and write-request audit middleware | Notifications and audit_logs | Actor, endpoint, status, ownership, no secret/body leakage |
| Reports | Attendance, visit, target and performance reporting; CSV exports | Aggregated from operational tables | Date filters, pagination, authorization and totals reconciliation |

All SQLAlchemy models, including the payroll lifecycle tables, are registered. `Backend/create_tables.py` imports the model modules and creates missing tables for a fresh database. No reviewed Alembic revision is committed; existing/shared DB upgrades require DB-owner review and a migration.

## Frontend integration

| Application | Connected workflows in source | Known incomplete / partial areas |
|---|---|---|
| Admin Dashboard (React) | Real admin login; live dashboard summary, employee/team/Team Lead data, attendance/leave, GPS list, visits, targets, performance, salary structures/assignments, reports, notifications, audit logs; payroll period lifecycle and actions | Main chart and attention badges are prototype/sample values; some controls are read-only or still call placeholder actions; no map tile provider; no PDF/Excel payroll export |
| Employee app (Flutter) | Login/secure token, profile, customer/retailer lookup, visit create/edit/submit, evidence upload, visit history, attendance history, targets/performance, paid salary statements | Live face/liveness unavailable so check-in/out blocked; full approval timeline/evidence image viewer and robust offline GPS/background sync need QA/completion |
| Team Lead app (Flutter) | Login/secure token, team roster, attendance/leave data, attendance approve/reject, visit history and review decisions, performance, payroll verification | Date-filtered attendance history, evidence image viewer, live map feed and Team Lead personal attendance remain incomplete/not exposed |

## External integrations / release boundaries

- Face recognition and liveness provider: not configured; attendance check-in/out remain blocked.
- S3 adapter: implemented; private bucket, IAM, retention and backup configuration are not supplied.
- Push notifications: in-app notifications exist; FCM/APNs device registration and delivery are not configured.
- Cloud deployment: explicitly on hold for this phase.
- Payroll policy: calculator uses configured salary components and explicit incentive threshold/cap. No unapproved proration, leave deductions or statutory rules are assumed.

## What 'ready for testing' means

The source-level implementation and test instructions are prepared. QA team must now execute the backend CI checks, fresh isolated PostgreSQL tests, three frontend CI/build checks, role/permission regression, payroll end-to-end, audit testing, and physical-device camera/GPS checks. Mark the known provider/migration gaps as Blocked rather than Passed. Do not mark the system production-ready or deployment-ready from source review alone.