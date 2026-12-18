# METS PRD Gap Register

Branch reviewed: `feature/attendance-verification`  
Reviewed commit: `6bb924d6fcf861b372df7767d9a339c541fe95b5`  
Source baseline: METS SRS/PRD revision 1.1

This register records repository observations against the supplied PRD. It distinguishes implemented code from verified end-to-end behavior. It does not define new business policy.

## Verified baseline

- GitHub Actions Backend CI completed successfully on the reviewed commit.
- CI compiled the backend, loaded 30 FastAPI routes, and ran 34 tests successfully.
- Backend modules exist for authentication, employees, teams/team leads, attendance, attendance corrections, leave, customers, retailers, visits, evidence, GPS tracking, approvals, targets, performance, notifications, audit logs, reports, and payroll configuration.
- Alembic configuration and environment wiring exist. `Backend/migrations/versions/` contains only `.gitkeep`; no migration revision is committed.
- Backend QA notes explicitly warn that `create_tables.py` uses SQLAlchemy `create_all` and is not a migration/upgrade mechanism.
- Employee Flutter attendance and visit stores are in-memory/mock implementations.
- Team Lead Flutter login is a preview flow with a demo ID and face-check screen, not backend authentication.
- Admin React currently uses hardcoded demo employee/team/visit data in its application source; its package has no API client dependency or API integration configuration visible in the inspected manifest.

## P0 — Release blockers / required before QA handover

### P0.1 Database migration baseline
**PRD:** Sections 10, 14, 18; PostgreSQL schema and migrations deliverable.

**Observed:** Alembic is configured, but no revision exists. The repository correctly avoids inventing an initial migration because the existing company database schema has not been reconciled.

**Work:**
1. Obtain a schema-only inspection/export from the database owner for the intended QA database.
2. Compare the live schema with registered SQLAlchemy metadata.
3. Prepare a reviewed baseline or initial migration appropriate to that database.
4. Verify upgrade and rollback on a disposable QA database.
5. Document backup, migration approval, and test-data seeding.

**Safety:** Do not run autogenerate/upgrade against a shared or production database before schema review. Do not drop/reset existing data.

### P0.2 API contract and versioning
**PRD:** Section 11 and API Catalogue (Table 5).

**Observed:** Existing unversioned routes remain available. The backend now also mounts all registered API routers under `/api/v1`, with a versioned current-user profile endpoint. A PRD-to-implementation route map is recorded in `Backend/API_CONTRACT_STATUS.md`. Several PRD operations are still absent or have different names (including auth session/password operations, payroll lifecycle, and report catalogue operations).

**Completed in this branch:** Backward-compatible `/api/v1` aliases and route-presence regression coverage.

**Remaining work:**
1. Agree canonical names and request/response schemas with all three frontend teams.
2. Identify and implement approved missing operations and payload mismatches.
3. Publish and review the generated OpenAPI contract.
4. Update frontend clients against the agreed contract and add endpoint-level integration tests.

### P0.3 End-to-end application integration
**PRD:** Sections 8, 15, 18.

**Observed:** Employee attendance/visit stores still use local mock data; Team Lead login is a preview flow; Admin React uses hardcoded sample data. Existing UI screens do not establish backend integration.

**Work:**
1. Connect Employee login/session, attendance history, visit creation/submission, evidence upload, and target views.
2. Connect Team Lead login/session, assigned-team data, attendance views, pending approvals, and review actions.
3. Connect Admin login/session, employee/team management, operations, targets, reports, and payroll configuration.
4. Verify every client call against the agreed API contract and role permissions.

### P0.4 Attendance scope gate
**PRD:** Revision 1.1, Sections 20.1–20.8, requires face verification for check-in and check-out.

**Current agreed release scope:** Face verification is deferred for now.

**Observed:** The current attendance check-in and check-out routes call the fail-closed face-provider dependency and return HTTP 503 while no provider is configured. This is consistent with the PRD's mandatory biometric rule, but means normal attendance cannot currently be exercised.

**Work:** Keep biometric implementation deferred. Record attendance as a blocked acceptance item until the project owner formally defines the temporary non-biometric release behavior or the face-verification phase is resumed. Do not add a client-side bypass, mock match flag, or silent exception.

## P1 — Core functional completeness

### P1.1 GPS offline synchronization and evidence
**PRD:** Sections 5.4, 12, 13.

**Observed:** GPS start/location/stop and live/history routes exist. Starting tracking now returns an existing active session rather than creating a duplicate session. Location requests accept a client-provided `recorded_at` timestamp; event-level idempotency keys and server-side duplicate reconciliation are not yet implemented.

**Completed in this branch:** GPS start idempotency and regression coverage; coordinate, accuracy, speed and timestamp edge-case tests.

**Remaining work:** Define the offline event contract, event idempotency key, server receipt timestamp, ordering/conflict behavior, retention, and synchronization tests. Confirm tracking interval/retention/geofence policy with the organization before enforcing values.

### P1.2 Field-visit evidence lifecycle
**PRD:** Sections 5.5, 6.1, 12.

**Observed:** Evidence upload validates JPEG/PNG file signatures and a 5 MB limit and stores files locally under a development uploads directory. Production private object storage, signed access, backup and retention configuration are not demonstrated.

**Work:** Add production storage adapter/configuration, authorization and upload/download integration tests, and documented retention/backup behavior. Keep local storage for development only.

### P1.3 Visit approval and audit
**PRD:** Sections 5.6, 12, 15.

**Observed:** Team Lead pending/approve/reject/request-correction routes and approval history exist. Validate all transition, team-isolation, mandatory-reason, repeated-action, notification and audit scenarios against PostgreSQL.

### P1.4 Target and performance calculations
**PRD:** Sections 5.7, 5.8, 7, 15.

**Observed:** Approved visits are counted for the `visits` metric. Other declared metrics return `calculation_available: false`. Employee and Team Lead performance routes currently load employee-assigned targets; team-assigned targets are not included in those performance responses. The target router has a separate team-target visit count path.

**Work:** Add metric-specific calculation only when its source data and definition are approved. Reconcile team-target visibility and attribution with the product owner before changing employee/team performance semantics. Add calculation reconciliation tests.

## P1 — Payroll policy gate

**PRD:** Sections 5.9 and 7.

**Observed:** Salary structure and employee salary assignment configuration endpoints and schema tests exist. Payroll calculation/approval/payment lifecycle is not demonstrated by the inspected router.

**Work:** Continue configuration and schema validation. Do not implement incentive thresholds, caps, proration, attendance/leave treatment, rounding, statutory deductions, or payment behavior until the organization supplies approved rules. Preserve effective dates and calculation snapshots when policy is provided.

## P2 — Operational readiness

- Verify refresh-token/session behavior, password reset and login audit coverage against the PRD.
- Verify employee/team reporting history and effective-dated assignments.
- Verify notification delivery; push delivery requires deployment-specific provider configuration.
- Verify report filters, pagination, access control, and PDF/Excel/CSV exports.
- Verify rate limits, HTTPS deployment, monitoring, backup/restore and retention configuration.
- Produce ER diagram, environment setup guide, API contract, test report, known-limitations list and QA handover checklist.

## QA handover exit criteria

- Reviewed database migration plan and successful isolated PostgreSQL upgrade.
- Backend regression and API integration tests pass against PostgreSQL.
- Role and record-level access tests pass for Admin, Team Lead and Employee.
- Employee, Team Lead and Admin workflows are connected to real APIs.
- Attendance biometric deferral is explicitly recorded as an out-of-scope/blocking acceptance decision for this release; no insecure bypass is introduced.
- Target calculations reconcile to approved source records.
- Payroll configuration is testable without unapproved payroll calculations.
- Known limitations, environment versions, seed data, setup instructions and test evidence are delivered to QA.


## Progress update — 18 December 2026

- Added regression coverage for GPS validation boundaries and idempotent GPS session start.
- Added backward-compatible `/api/v1` route aliases while retaining existing paths.
- Added payroll salary-component override validation: assignment override keys must be valid component codes and must exist in the selected salary structure.
- Added PRD-to-current-route mapping in `Backend/API_CONTRACT_STATUS.md`.
- Backend CI passed on commit `8048d89434f2067f025b375292b079aca3117beb` (42 tests; see [run 107](https://github.com/kolaSandeep-07/METS-Application/actions/runs/50336466611)).
- This update does not close the PostgreSQL migration, real face-provider, production object-storage, missing payroll lifecycle, business-rule, frontend integration, or end-to-end QA gates.


- Latest regression update: visit schema validation covers party identifiers and approval reasons; Backend CI passed 48 tests on `ba36844dc964a56ae07d7da264c4c630b2bee4a7` ([run 113](https://github.com/kolaSandeep-07/METS-Application/actions/runs/50336762874)).
