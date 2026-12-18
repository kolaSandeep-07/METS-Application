# METS Backend

FastAPI backend for the Marketing Executive Tracking System.

## Local setup

Run these commands from the `Backend` directory in PowerShell:

```powershell
py -m venv venv
.\venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements-dev.txt
```

Create a local `.env` file (never commit it) with the required database and signing configuration:

```dotenv
DATABASE_URL=postgresql+psycopg://<user>:<password>@localhost:5432/<database>
SECRET_KEY=<long-random-secret>
```

Start the API:

```powershell
uvicorn app.main:app --reload
```

- Swagger UI: `http://127.0.0.1:8000/docs`
- Liveness: `http://127.0.0.1:8000/health`
- Database readiness: `http://127.0.0.1:8000/health/ready`

## Database schema

New development databases can use `python create_tables.py` to create tables
from the registered SQLAlchemy models.

Alembic migration tooling is configured in `alembic.ini` and `migrations/`.
There is intentionally no fabricated initial migration: before upgrading an
existing company database, inspect and reconcile its live schema with the
models, then create a reviewed baseline. See `migrations/README.md`.

## Implemented API areas

Authentication and role-based access, employee/team administration, attendance
and Team Lead approvals, attendance correction requests, leave requests,
customers and retailers, field visits and approvals, private visit evidence,
GPS tracking, targets, performance summaries, in-app notifications, audit logs,
and reporting endpoints.

## External configuration and policy gates

- Attendance check-in/check-out remain blocked until the approved face and
  liveness verification provider is configured. Do not bypass this gate.
- Payroll calculations must not be enabled until HR/company-approved salary,
  incentive, leave, attendance, and statutory deduction policies are supplied.
- Push notifications require deployment-specific FCM/APNs credentials and
  provider configuration; in-app notifications work independently.
- Evidence files use private local storage for development. Production should
  configure a private object-storage provider and backup/retention controls.

## Tests

From `Backend`:

```powershell
pytest -q tests
python -m compileall -q app migrations
```
