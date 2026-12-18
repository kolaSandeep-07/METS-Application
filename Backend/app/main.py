
from fastapi import FastAPI, Depends, HTTPException, status
from app.routers import auth
from app.core.dependencies import get_current_user
from app.models.user import User
from app.routers import employees
from app.routers import team_leads
from app.routers import admin
from app.routers import attendance
from app.routers import team_lead_attendance
from app.routers import leave
from app.routers import customers, retailers, visits, gps_tracking
from app.routers import evidence
from app.routers import approvals
from app.routers import target
from app.routers import performance
from app.routers import notifications
from app.routers import face_verification
from app.routers import audit_logs
from sqlalchemy import text
from app.database import SessionLocal, engine
from app.core.security import decode_access_token
from app.models.audit_log import AuditLog
from app.routers import visit_history
from app.routers import reports
from app.routers import attendance_corrections
from app.routers import payroll
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(
    swagger_ui_parameters={
        "persistAuthorization": True
    },
    title="METS Backend",
    description="Backend API for the METS Employee App",
    version="1.0.0"
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Record write requests without storing request bodies, credentials, or personal payloads.
@app.middleware("http")
async def audit_write_requests(request, call_next):
    response = await call_next(request)
    method = request.method.upper()
    path = request.url.path

    if method not in {"POST", "PUT", "PATCH", "DELETE"} and path != "/api/v1/auth/login":
        return response
    if path.startswith("/api/v1/audit-logs"):
        return response

    action = (
        "LOGIN" if path == "/api/v1/auth/login"
        else "CREATE" if method == "POST"
        else "DELETE" if method == "DELETE"
        else "UPDATE"
    )
    parts = [part for part in path.strip("/").split("/") if part]
    if parts[:2] == ["api", "v1"]:
        parts = parts[2:]
    resource_type = (parts[0] if parts else "unknown").lower()[:100]
    resource_id = parts[-1][:100] if len(parts) > 1 and parts[-1].isdigit() else None

    actor_user_id = None
    authorization = request.headers.get("authorization", "")
    if authorization.lower().startswith("bearer "):
        payload = decode_access_token(authorization.split(" ", 1)[1])
        if payload:
            try:
                actor_user_id = int(payload.get("sub"))
            except (TypeError, ValueError):
                actor_user_id = None

    db = SessionLocal()
    try:
        db.add(AuditLog(
            actor_user_id=actor_user_id,
            action=action,
            resource_type=resource_type,
            resource_id=resource_id,
            endpoint=path[:500],
            http_method=method,
            status_code=response.status_code,
            ip_address=request.client.host if request.client else None,
            user_agent=request.headers.get("user-agent", "")[:255] or None,
        ))
        db.commit()
    except Exception:
        db.rollback()
        # Audit persistence must not turn a successful business request into a 500.
    finally:
        db.close()

    return response


@app.get("/")
def home():
    return {
        "message": "METS Backend is running"
    }


@app.get("/health")
def health_check():
    """Liveness probe: confirms the API process is responding."""
    return {
        "status": "healthy"
    }


@app.get("/health/ready")
def readiness_check():
    """Readiness probe: confirms the application can reach PostgreSQL."""
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail={
                "status": "not_ready",
                "database": "unavailable",
            },
        )

    return {
        "status": "ready",
        "database": "connected",
    }

# Publish one canonical API namespace. All application endpoints use /api/v1.
API_ROUTERS = (
    auth.router,
    employees.router,
    team_leads.router,
    admin.router,
    attendance.router,
    team_lead_attendance.router,
    leave.router,
    customers.router,
    retailers.router,
    visits.router,
    gps_tracking.router,
    evidence.router,
    approvals.router,
    target.router,
    performance.router,
    notifications.router,
    face_verification.router,
    audit_logs.router,
    visit_history.router,
    reports.router,
    attendance_corrections.router,
    payroll.router,
)

for api_router in API_ROUTERS:
    app.include_router(api_router, prefix="/api/v1")


@app.get("/api/v1/auth/me")
def get_my_profile(
    current_user: User = Depends(get_current_user)
):
    return {
        "id": current_user.id,
        "full_name": current_user.full_name,
        "email": current_user.email,
        "role": current_user.role
    }