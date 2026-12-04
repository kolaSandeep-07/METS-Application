
from fastapi import FastAPI
from app.routers import auth
from fastapi import Depends
from app.core.dependencies import get_current_user
from app.models.user import User

app = FastAPI(
    title="FieldForce Backend",
    description="Backend API for the FieldForce Employee App",
    version="1.0.0"
)


@app.get("/")
def home():
    return {
        "message": "FieldForce Backend is running"
    }


@app.get("/health")
def health_check():
    return {
        "status": "healthy"
    }

app.include_router(auth.router)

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