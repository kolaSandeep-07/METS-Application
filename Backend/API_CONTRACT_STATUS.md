# METS API Contract Status

Reviewed against SRS/PRD revision 1.1 and backend branch `feature/attendance-verification`.

## Versioning

All registered backend routers are exposed at both their existing unversioned paths and the backward-compatible `/api/v1` prefixed paths. The current-user profile is available at both `/auth/me` and `/api/v1/auth/me`. Existing mobile/web clients can continue using current paths while clients migrate to the versioned namespace.

This prefixing does not rename endpoints or create business operations that are not implemented.

## PRD API catalogue mapping

| PRD API group / requested operation | Current backend route(s) | Status / note |
|---|---|---|
| Authentication login | `POST /auth/login` | Implemented; also available under `/api/v1`. |
| Authentication logout, refresh, forgot-password, reset-password | No matching route found in current auth router | Not implemented; do not treat access-token expiry as refresh/logout support. |
| Current user profile | `GET /auth/me` | Implemented; versioned alias added. |
| Employee self profile | `GET /employees/me` | Implemented in employee router. |
| Employee CRUD catalogue | Employee and Admin routers expose role-specific operations under `/employees` and `/admin` | Does not exactly match the PRD's generic `/employees/{id}` CRUD contract; map each operation before client migration. |
| Team management | Admin team routes under `/admin/teams`; Team Lead routes under `/team-leads` | Does not exactly match the PRD's generic `/teams` paths. |
| Attendance check-in/check-out/history | `POST /attendance/check-in`, `POST /attendance/check-out`, `GET /attendance`, `GET /attendance/my-history` | Implemented; check-in/out remain fail-closed until a real face and liveness provider is configured. |
| Team attendance | `GET /team-leads/attendance`, `GET /team-leads/attendance-summary`, `GET /team-leads/employees/{employee_id}/attendance-history`, `PATCH /team-leads/attendance/{attendance_id}/review` | Implemented with Team Lead team scoping; verify on PostgreSQL during QA. |
| GPS tracking | `POST /tracking/start`, `POST /tracking/location`, `POST /tracking/stop`, `GET /tracking/live`, `GET /tracking/history/{employee_id}` | Implemented. GPS start is idempotent for an existing active session. |
| Visits | `POST /visits`, `GET /visits`, `GET /visits/{visit_id}`, `PUT/PATCH /visits/{visit_id}`, `POST /visits/{visit_id}/submit` | Implemented. |
| Visit photos/evidence | `/visits/{visit_id}/evidence` and `/visits/{visit_id}/evidence/{evidence_id}/file` | Implemented using local development storage; production private object storage is not configured. |
| Visit approvals | `GET /approvals/pending`, `POST /approvals/{visit_id}/approve`, `POST /approvals/{visit_id}/reject`, `POST /approvals/{visit_id}/request-correction`, `GET /approvals/{visit_id}/history` | Implemented; PostgreSQL transition/isolation tests remain required. |
| Targets | `/targets`, `/targets/my`, `/targets/team`, `/targets/{target_id}` and progress operation | Implemented with the current route names. PRD aliases such as `/targets/assign`, `/targets/my-targets`, and `/targets/achievement` are not established by this mapping. |
| Performance | `GET /performance/me`, `GET /performance/team`, `GET /performance/admin-summary` | Visits metric is calculated from approved visits. Other metric types remain explicitly unavailable; team-target attribution is not implemented in employee/team performance responses. |
| Payroll | `/payroll/salary-structures`, `/payroll/salary-assignments` | Configuration only. Payroll calculation, verification, approval, payment and employee salary statement lifecycle are not implemented. |
| Reports | `/reports/dashboard-summary`, `/reports/employee-performance`, `/reports/team-performance`, CSV exports for employee/team performance | PRD attendance/visits/targets/payroll report catalogue is not fully implemented. |

All paths above are also served beneath `/api/v1` unless otherwise stated. The path prefix provides version compatibility; it does not imply that the PRD's differently named operations or missing workflows are complete.

## Remaining contract work

1. Agree canonical names and request/response schemas with all three frontend teams.
2. Add compatibility aliases only where the product owner approves their semantics.
3. Add endpoint-level contract tests for authentication, authorization, pagination, error responses and payloads.
4. Publish and review the generated OpenAPI document against the PRD catalogue.
5. Verify the contract against an isolated PostgreSQL QA database and integrated app builds.

## Explicit release dependencies

- Database schema reconciliation and reviewed Alembic migration baseline.
- Real face recognition and liveness provider configuration before attendance acceptance testing.
- Production private object storage configuration for evidence.
- Approved target metric definitions and team-target attribution rules.
- Approved payroll rules and the missing payroll lifecycle.
- End-to-end testing across Employee, Team Lead and Admin applications.
