# METS API Contract Status

**Branch:** `feature/attendance-verification`  
**API version:** `/api/v1`  
**Reviewed:** 19 December 2026

## Canonical routing

All application routers are mounted only beneath `/api/v1`. The root `/`, `/health`, and `/health/ready` probes remain unversioned. There are no supported unversioned aliases for application routes. Do not configure clients to call `/auth/login`, `/attendance`, or other legacy unprefixed paths.

Swagger: `/docs`  
OpenAPI JSON: `/openapi.json`

## Authentication and role access

- `POST /api/v1/auth/login` — email, or employee identifier (employee code/mobile), plus password. Returns `access_token`, `token_type`, and a user object containing id, full_name, email and role.
- `GET /api/v1/auth/me` — authenticated current user.
- `POST /api/v1/auth/change-password` — authenticated password change.
- Send `Authorization: Bearer <access_token>` on protected requests.
- Roles: `admin`, `team_lead`, `employee`. The backend enforces role and active profile checks.

Refresh-token, logout/revocation, forgot-password and reset-password workflows are not implemented. Do not simulate them in a client.

## Implemented route groups

All paths below are prefixed with `/api/v1`.

| Feature | Routes / behavior | Notes |
|---|---|---|
| Employee self-service | `GET /employees/me` and employee router operations | Check exact schemas in Swagger. |
| Admin employee/team management | `/admin/*` | Admin-only operations; use Swagger request models. |
| Team Lead roster | `/team-leads/*` | Team Lead-scoped access. |
| Attendance | `POST /attendance/check-in`, `POST /attendance/check-out`, `GET /attendance`, `GET /attendance/my-history` | Check-in/out return 503 while real face/liveness provider is unavailable. |
| Team attendance | `/team-leads/attendance*`, employee attendance history and review routes | Team-scoped; verify with PostgreSQL QA data. |
| GPS tracking | `POST /tracking/start`, `POST /tracking/location`, `POST /tracking/stop`, `GET /tracking/live`, `GET /tracking/history/{employee_id}` | Start is idempotent for an existing active session. |
| Visits | `POST /visits`, `GET /visits`, `GET /visits/{visit_id}`, `PUT/PATCH /visits/{visit_id}`, `POST /visits/{visit_id}/submit` | Employee-owned creation/editing; role-scoped reads. |
| Visit evidence | `/visits/{visit_id}/evidence*` | Private local storage for development; optional private S3 adapter streams through authenticated visit-scoped routes. Production bucket/IAM/retention still need configuration. |
| Visit approvals | `GET /approvals/pending`, `POST /approvals/{visit_id}/approve`, `/reject`, `/request-correction`, `GET /approvals/{visit_id}/history` | Team Lead review; state and scope checks. |
| Targets | `/targets*`, `GET /targets/achievement` | Achievement summary supports role-scoped team/employee target assignments and period filtering. Only approved-visit progress is calculated; unsupported metrics return `calculation_available: false`. |
| Performance | `GET /performance/me`, `GET /performance/team`, `GET /performance/admin-summary` | Approved-visit metric is calculated; other metric definitions/team target attribution are incomplete. |
| Leave, customers, retailers | `/leave*`, `/customers*`, `/retailers*` | Use Swagger for exact verbs and schemas. |
| Notifications | `GET /notifications`, `GET /notifications/me`, `GET /notifications/unread-count`, `PATCH /notifications/{id}`, `PATCH /notifications/{id}/read`, `PATCH /notifications/read-all` | In-app inbox and read-state management are available. Push device registration/delivery still requires provider configuration. |
| Payroll | `/payroll/salary-structures`, `/payroll/salary-assignments`, `/payroll/periods`, `/payroll/periods/{id}/calculate`, `/payroll/periods/{id}/records`, `/payroll/team/pending`, `/payroll/records/{id}/verify`, `/payroll/periods/{id}/approve`, `/payroll/records/{id}/hold`, `/payroll/records/{id}/payment`, `/payroll/records/{id}/reverse`, `/payroll/periods/{id}/report.csv`, `/payroll/me/statements` | Full SRS lifecycle is implemented; use `PAYROLL_API_GUIDE.md`. Verify against isolated PostgreSQL. |
| Reports | `GET /reports/dashboard-summary`, `GET /reports/employee-performance`, `GET /reports/team-performance`, CSV exports, `GET /reports/attendance`, `GET /reports/visits`, `GET /reports/targets` | Attendance, visit and target report endpoints now support bounded date ranges, pagination and role/record scoping. Payroll period and record data are available through payroll endpoints; a consolidated payroll export is not yet implemented. |
| Audit | `/audit-logs*` | Write actions are logged without request bodies. |
| Face demo | `/face*` | Demo capture is not face matching or liveness. |

## Known backend release dependencies

1. No reviewed Alembic revision exists. A schema baseline must be generated/reviewed against the intended database; do not run an unreviewed migration on company data.
2. Attendance check-in/check-out intentionally fail closed until an approved face/liveness provider is configured. No frontend bypass is allowed.
3. Payroll calculation uses effective-dated salary components and explicitly configured incentive eligibility. Attendance/performance inputs are snapshotted; no attendance/leave proration or statutory deduction policy is assumed.
4. S3 evidence adapter is implemented, but production bucket/IAM/retention are not configured. Push delivery and face/liveness providers still require provider selection/credentials. Deployment secrets are environment-specific.
5. End-to-end PostgreSQL tests and integration tests for all three frontends remain required.

## Verification note

GitHub Actions Backend CI run **50344596385** completed successfully on the handoff commit `6f955e55f6782c0953caa0c88ba981b6a350933c`. This confirms the configured CI job only; it does not prove production readiness or live PostgreSQL/frontend integration.


## Deployment configuration added — 19 December 2026

- Backend Dockerfile: Python 3.12, non-root runtime user, readiness health check.
- Docker Compose: FastAPI service and PostgreSQL 16 with persistent volumes and database health dependency.
- Environment template: database, JWT, CORS and token lifetime variables.
- CORS origins and JWT token lifetime are environment-configurable; missing/placeholder/short JWT secrets are rejected.
- See `Backend/README.md` for local Docker startup and production release gates.

This provides container packaging, not a cloud deployment. Production hosting, HTTPS, managed secrets, backups, monitoring, provider credentials, and reviewed database migrations remain deployment-owner tasks.

## Evidence storage integration

The evidence API supports `EVIDENCE_STORAGE_BACKEND=local|s3`. S3 mode uses the AWS SDK credential chain and a private bucket configured by `AWS_S3_BUCKET` and `AWS_REGION`. Uploads and downloads remain behind authenticated, visit-scoped API routes; no public bucket URL is returned. See `Backend/README.md` and `.env.example`.


## Payroll lifecycle API details

See `PAYROLL_API_GUIDE.md` for request sequence, roles, calculation semantics, exception handling, and policy boundaries. Team Lead verification is team-scoped. Admin approval is blocked until all generated records are verified and all skipped employee exceptions are resolved. Employee statement endpoints expose only the employee's own approved records with a payment ledger entry (paid or reversed).
