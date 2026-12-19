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


## Docker deployment

The backend now includes a Docker image and a Docker Compose stack for the API
and PostgreSQL. This is a deployment starting point, not a completed production
hosting setup.

1. Copy `.env.example` to `.env`.
2. Replace `POSTGRES_PASSWORD` and `SECRET_KEY` with unique strong values.
   Keep the database URL password in sync with `POSTGRES_PASSWORD`.
3. Set `CORS_ORIGINS` to the exact deployed Admin Dashboard origin(s), and
   leave `CORS_ALLOW_ORIGIN_REGEX` empty in production.
4. Build and start the services:

   ```powershell
   docker compose up --build -d
   docker compose ps
   ```

5. Confirm liveness at `http://127.0.0.1:8000/health` and database readiness
   at `http://127.0.0.1:8000/health/ready`.

The Compose stack persists PostgreSQL data and private visit uploads in named
volumes. PostgreSQL is bound to localhost by default. Do not expose its port
publicly.

### Database initialization and production release gates

The Compose stack intentionally does **not** run schema creation or migrations
automatically. For a brand-new disposable development database only, initialize
tables from SQLAlchemy metadata with:

```powershell
docker compose run --rm api python create_tables.py
```

Do not use that command as a production upgrade procedure. For production,
the database owner must inspect the existing schema, approve a reviewed Alembic
baseline/revision, take a backup, and apply migrations through the release
process. There is currently no reviewed initial migration in this repository.

A production release also still requires HTTPS termination, managed secret
storage, database backup/restore validation, monitoring/log retention, a
private object-storage provider for evidence, and configured biometric and
push-notification providers. The included Compose file is suitable for local
integration and controlled single-host evaluation; it is not a substitute for
those deployment controls.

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

## Testing handover

See `TESTING_HANDOVER.md` for exact QA database setup, automated checks, API/security regression, payroll workflow and frontend test steps. Cloud deployment is intentionally on hold.

## External configuration and policy gates

- Attendance check-in/check-out remain blocked until the approved face and
  liveness verification provider is configured. Do not bypass this gate.
- Payroll lifecycle endpoints are implemented. Configure only approved salary components and incentive eligibility; attendance/leave proration and statutory deductions are not inferred.
- Push notifications require deployment-specific FCM/APNs credentials and
  provider configuration; in-app notifications work independently.
- Evidence files use private local storage for development. Production should
  configure a private object-storage provider and backup/retention controls.

## Visit evidence storage

The evidence router supports two storage backends:

- `EVIDENCE_STORAGE_BACKEND=local` — private local filesystem storage for development.
- `EVIDENCE_STORAGE_BACKEND=s3` — private S3-compatible storage using the AWS SDK credential chain.

For S3, configure `AWS_S3_BUCKET`, `AWS_REGION`, and an IAM role/policy that grants only the required bucket object operations. Keep the bucket private and block public access. The API streams evidence through authenticated, visit-scoped endpoints; it does not expose public object URLs. Server-side encryption defaults to AES256 and can be configured for KMS.

The adapter and API integration are implemented, but production use still requires an actual bucket, IAM permissions, backup/retention policy, and deployment credentials. Do not put AWS access keys in Git or the frontend.

## Tests

From `Backend`:

```powershell
pytest -q tests
python -m compileall -q app migrations
```
