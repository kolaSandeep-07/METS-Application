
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

app = FastAPI(
    swagger_ui_parameters={
        "persistAuthorization": True
    },
    title="METS Backend",
    description="Backend API for the METS Employee App",
    version="1.0.0"
)


# Record write requests without storing request bodies, credentials, or personal payloads.
@app.middleware("http")
async def audit_write_requests(request, call_next):
    response = await call_next(request)
    method = request.method.upper()
    path = request.url.path

    if method not in {"POST", "PUT", "PATCH", "DELETE"} and path != "/auth/login":
        return response
    if path.startswith("/audit-logs"):
        return response

    action = (
        "LOGIN" if path == "/auth/login"
        else "CREATE" if method == "POST"
        else "DELETE" if method == "DELETE"
        else "UPDATE"
    )
    parts = [part for part in path.strip("/").split("/") if part]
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

app.include_router(auth.router)
app.include_router(employees.router)
app.include_router(team_leads.router)
app.include_router(admin.router)
app.include_router(attendance.router)
app.include_router(team_lead_attendance.router)
app.include_router(leave.router)

app.include_router(customers.router)
app.include_router(retailers.router)
app.include_router(visits.router)
app.include_router(gps_tracking.router)
app.include_router(evidence.router)
app.include_router(approvals.router)
app.include_router(target.router)
app.include_router(performance.router)
app.include_router(notifications.router)
app.include_router(face_verification.router)
app.include_router(audit_logs.router)
app.include_router(visit_history.router)
app.include_router(reports.router)
app.include_router(attendance_corrections.router)
app.include_router(payroll.router)

@app.get("/auth/me")
def get_my_profile(
    current_user: User = Depends(get_current_user)
):
    return {
        "id": current_user.id,
        "full_name": current_user.full_name,
        "email": current_user.email,
        "role": current_user.role
    }