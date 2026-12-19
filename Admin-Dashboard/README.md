# METS Admin Dashboard

React + TypeScript + Vite Admin Dashboard for the Market Executive Tracking & BDE Management System.

## Connected API workflows

The dashboard authenticates through the METS API and loads live data for the dashboard summary, employees, teams, Team Leads, attendance/leave, GPS tracking, field visits, targets, performance, salary structures and assignments, reports, notifications, and audit logs.

Payroll is connected to the lifecycle endpoints:
- Create a payroll period and calculate its draft.
- Review generated employee records and calculation exceptions.
- Approve only after Team Lead verification and exception resolution.
- Place/release payment holds, record payments, and reverse payments with reasons.

Some screens remain partial or read-only. GPS map tiles require a map provider; live face/liveness verification is not configured; target calculations are currently supported only for approved visits; payroll policy values must be configured by the organization. The dashboard must not present demo values as live operational results.

## Local run

```powershell
npm.cmd install
npm.cmd run dev
```

Set `VITE_API_BASE_URL` when the API is not running at the default `http://127.0.0.1:8000/api/v1`.

## Build check

```powershell
npm.cmd run build
```

The production bundle is written to `dist/`. Cloud deployment is intentionally outside this testing handover.