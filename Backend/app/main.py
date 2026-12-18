
from fastapi import FastAPI, Depends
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

app = FastAPI(
    swagger_ui_parameters={
        "persistAuthorization": True
    },
    title="METS Backend",
    description="Backend API for the METS Employee App",
    version="1.0.0"
)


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