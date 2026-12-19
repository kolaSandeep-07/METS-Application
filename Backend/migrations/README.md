# Database migrations

This repository uses Alembic against the application's SQLAlchemy metadata.

## Configure

1. Create/activate the backend virtual environment.
2. Install dependencies with `pip install -r requirements-dev.txt`.
3. Set `DATABASE_URL` in your local, untracked `.env` file.

## Existing database (important)

Do **not** run `alembic upgrade head` against an existing company database until
its current schema has been inspected and reconciled with a reviewed baseline.
The repository intentionally does not include a fabricated initial migration:
that could try to recreate existing tables or silently mark an incompatible
schema as current.

For a new empty development database, generate and review the initial revision:

```powershell
alembic revision --autogenerate -m "initial schema"
```

Inspect the generated file carefully, then apply it:

```powershell
alembic upgrade head
```

For an existing database, first compare the live schema with
`Base.metadata`, create a baseline migration that accurately represents the
deployed schema, and only then stamp the database at that reviewed revision.
Never use `create_tables.py` as a schema-upgrade mechanism; SQLAlchemy
`create_all` does not alter existing tables.

Migration files must be committed with the model changes they introduce.
