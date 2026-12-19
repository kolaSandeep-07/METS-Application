
import os

from fastapi import FastAPI, Depends, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text

from app.database import SessionLocal, engine
from app.core.dependencies import get_current_user
from app.core.security import decode_access_token
from app.models.user import User
from app.models.audit_log import AuditLog

from app.routers import (
    auth,
    employees,
    team_leads,
    admin,
    attendance,
    team_lead_attendance,
    team_lead_personal_attendance,
    leave,
    customers,
    retailers,
    visits,
    gps_tracking,
    evidence,
    approvals,
    target,
    performance,
    notifications,
    face_verification,
    audit_logs,
    visit_history,
    reports,
    attendance_corrections,
    payroll,
)

app = FastAPI(
    title="METS Backend",
    description="Backend API for the METS Employee App",
    version="1.0.0",
    swagger_ui_parameters={
        "persistAuthorization": True
    },
)

# --------------------------------------------------
# AUDIT WRITE REQUESTS
# --------------------------------------------------

@app.middleware("http")
async def audit_write_requests(request, call_next):
    response = await call_next(request)

    method = request.method.upper()
    path = request.url.path

    if method not in {"POST", "PUT", "PATCH", "DELETE"}:
        return response

    if path.startswith("/api/v1/audit-logs"):
        return response

    action = (
        "LOGIN"
        if path == "/api/v1/auth/login"
        else "CREATE"
        if method == "POST"
        else "DELETE"
        if method == "DELETE"
        else "UPDATE"
    )

    parts = [
        part for part in path.strip("/").split("/")
        if part
    ]

    if parts[:2] == ["api", "v1"]:
        parts = parts[2:]

    resource_type = (
        parts[0] if parts else "unknown"
    ).lower()[:100]

    resource_id = (
        parts[-1][:100]
        if len(parts) > 1 and parts[-1].isdigit()
        else None
    )

    actor_user_id = None

    authorization = request.headers.get(
        "authorization", ""
    )

    if authorization.lower().startswith("bearer "):
        payload = decode_access_token(
            authorization.split(" ", 1)[1]
        )

        if payload:
            try:
                actor_user_id = int(payload.get("sub"))
            except (TypeError, ValueError):
                actor_user_id = None

    db = SessionLocal()

    try:
        db.add(
            AuditLog(
                actor_user_id=actor_user_id,
                action=action,
                resource_type=resource_type,
                resource_id=resource_id,
                endpoint=path[:500],
                http_method=method,
                status_code=response.status_code,
                ip_address=(
                    request.client.host
                    if request.client else None
                ),
                user_agent=(
                    request.headers.get("user-agent", "")[:255]
                    or None
                ),
            )
        )

        db.commit()

    except Exception:
        db.rollback()

    finally:
        db.close()

    return response



# --------------------------------------------------
# HEALTH ENDPOINTS
# --------------------------------------------------

@app.get("/")
def home():
    return {
        "message": "METS Backend is running"
    }


@app.get("/health")
def health_check():
    return {
        "status": "healthy"
    }


@app.get("/health/ready")
def readiness_check():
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


# --------------------------------------------------
# API ROUTERS
# --------------------------------------------------

API_ROUTERS = (
    auth.router,
    employees.router,
    team_leads.router,
    admin.router,
    attendance.router,
    team_lead_attendance.router,
    team_lead_personal_attendance.router,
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
    app.include_router(
        api_router,
        prefix="/api/v1"
    )


# --------------------------------------------------
# AUTHENTICATED USER PROFILE
# --------------------------------------------------

@app.get("/api/v1/auth/me")
def get_my_profile(
    current_user: User = Depends(get_current_user)
):
    return {
        "id": current_user.id,
        "full_name": current_user.full_name,
        "email": current_user.email,
        "role": current_user.role,
    }


# --------------------------------------------------
# GLOBAL CORS WRAPPER
# Wrap the complete ASGI application so CORS headers are
# also applied to unhandled 500 responses from API routes.
# This lets browser clients display the real API error
# instead of reporting a misleading network/CORS failure.
# --------------------------------------------------

# Configure exact browser origins per environment. The localhost regex is
# retained only as a development default; production deployments should set
# CORS_ORIGINS and leave CORS_ALLOW_ORIGIN_REGEX empty.
cors_origins = [
    origin.strip().rstrip("/")
    for origin in os.getenv(
        "CORS_ORIGINS",
        "http://localhost:5173,http://127.0.0.1:5173,http://localhost:57447,http://127.0.0.1:57447",
    ).split(",")
    if origin.strip()
]
cors_origin_regex = os.getenv(
    "CORS_ALLOW_ORIGIN_REGEX",
    r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
).strip() or None

app = CORSMiddleware(
    app=app,
    allow_origins=cors_origins,
    allow_origin_regex=cors_origin_regex,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "Accept"],
)
