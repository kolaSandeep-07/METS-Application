from datetime import datetime, timezone

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.dependencies import get_db, get_current_user
from app.database import Base
from app.models.audit_log import AuditLog
from app.routers.audit_logs import router


engine = create_engine(
    "sqlite://",
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)
Base.metadata.create_all(bind=engine)

app = FastAPI()
app.include_router(router)


def override_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


def test_audit_logs_are_admin_only_and_filterable():
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: type(
        "TestUser", (), {"id": 1, "role": "admin", "is_active": True}
    )()
    db = TestingSessionLocal()
    db.add_all([
        AuditLog(
            actor_user_id=None, action="LOGIN", resource_type="auth",
            endpoint="/auth/login", http_method="POST", status_code=200,
            created_at=datetime.now(timezone.utc),
        ),
        AuditLog(
            actor_user_id=1, action="UPDATE", resource_type="employee",
            resource_id="12", endpoint="/employees/12", http_method="PATCH",
            status_code=200, created_at=datetime.now(timezone.utc),
        ),
    ])
    db.commit()
    db.close()
    try:
        with TestClient(app) as client:
            response = client.get("/audit-logs", params={"resource_type": "employee"})
        assert response.status_code == 200
        payload = response.json()
        assert payload["total"] == 1
        assert payload["items"][0]["resource_id"] == "12"
    finally:
        app.dependency_overrides.clear()


def test_audit_logs_reject_non_admin():
    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_current_user] = lambda: type(
        "TestUser", (), {"id": 2, "role": "employee", "is_active": True}
    )()
    try:
        with TestClient(app) as client:
            response = client.get("/audit-logs")
        assert response.status_code == 403
    finally:
        app.dependency_overrides.clear()
