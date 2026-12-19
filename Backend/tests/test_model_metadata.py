from sqlalchemy import create_engine, inspect
from sqlalchemy.pool import StaticPool

import app.models  # noqa: F401 - register all mapped models
from app.database import Base


def test_all_registered_models_create_tables_on_sqlite():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    try:
        Base.metadata.create_all(bind=engine)
        tables = set(inspect(engine).get_table_names())
        expected = {
            "users",
            "employee_profiles",
            "teams",
            "attendance",
            "gps_tracking_sessions",
            "gps_locations",
            "attendance_correction_requests",
            "field_visits",
            "visit_evidence",
            "targets",
            "notifications",
            "audit_logs",\n            "salary_structures",\n            "employee_salary_assignments",\n            "payroll_periods",\n            "payroll_records",\n            "payroll_payments",
        }
        assert expected.issubset(tables)
    finally:
        engine.dispose()
