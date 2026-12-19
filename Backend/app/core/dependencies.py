
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.orm import Session

from app.database import SessionLocal
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.models.team_lead import TeamLeadProfile
from app.core.security import decode_access_token


# Extract Bearer token from the Authorization header
bearer_scheme = HTTPBearer()


# Database session dependency
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


# Get the currently authenticated user
def get_current_user(
    credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme),
    db: Session = Depends(get_db)
):
    token = credentials.credentials

    # Decode and verify JWT
    payload = decode_access_token(token)

    if payload is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
            headers={"WWW-Authenticate": "Bearer"}
        )

    # Read user ID from JWT subject
    user_id = payload.get("sub")

    if user_id is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token payload"
        )

    # Find user in database
    try:
        user_id = int(user_id)
    except (ValueError, TypeError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid user ID in token"
        )

    user = db.query(User).filter(User.id == user_id).first()

    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User not found"
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is inactive"
        )

    # Re-check role-specific profile state on every authenticated request.
    # This immediately revokes access when an admin deactivates a profile,
    # even if the user still holds a previously issued, unexpired JWT.
    if user.role == "employee":
        active_profile = db.query(EmployeeProfile.id).filter(
            EmployeeProfile.user_id == user.id,
            EmployeeProfile.is_active.is_(True),
        ).first()
        if not active_profile:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Employee profile is inactive or unavailable",
            )
    elif user.role == "team_lead":
        active_profile = db.query(TeamLeadProfile.id).filter(
            TeamLeadProfile.user_id == user.id,
            TeamLeadProfile.is_active.is_(True),
        ).first()
        if not active_profile:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Team Lead profile is inactive or unavailable",
            )

    return user

# Supported application roles
VALID_ROLES = {
    "employee",
    "team_lead",
    "admin"
}


# Check whether the logged-in user has permission
def require_roles(*allowed_roles: str):

    invalid_roles = set(allowed_roles) - VALID_ROLES

    if invalid_roles:
        raise ValueError(
            f"Invalid roles configured: {invalid_roles}"
        )

    def role_checker(
        current_user: User = Depends(get_current_user)
    ) -> User:

        if current_user.role not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail={
                    "code": "FORBIDDEN_ROLE",
                    "message": "You do not have permission to access this resource."
                }
            )

        return current_user

    return role_checker
