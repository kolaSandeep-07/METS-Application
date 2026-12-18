from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from sqlalchemy import or_

from app.core.dependencies import get_db
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.models.team_lead import TeamLeadProfile
from app.schemas.user import LoginRequest
from app.core.security import verify_password, create_access_token

router = APIRouter(
    prefix="/auth",
    tags=["Authentication"]
)


@router.post("/login")
def login(
    login_data: LoginRequest,
    db: Session = Depends(get_db)
):
    # Support email (all roles) and employee code/mobile (employee app).
    identifier = login_data.identifier or (str(login_data.email) if login_data.email else "")
    matches = (
        db.query(User)
        .outerjoin(EmployeeProfile, EmployeeProfile.user_id == User.id)
        .filter(or_(
            User.email == identifier,
            EmployeeProfile.employee_code == identifier,
            EmployeeProfile.mobile == identifier,
        ))
        .all()
    )

    if len(matches) > 1:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This login identifier matches multiple accounts. Contact an administrator.",
        )

    user = matches[0] if matches else None

    # Check whether user exists
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password"
        )

    # Verify password against stored hash
    if not verify_password(
        login_data.password,
        user.hashed_password
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password"
        )

    # Check whether account is active
    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is inactive"
        )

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

    # Generate JWT token
    access_token = create_access_token(
        data={
            "sub": str(user.id),
            "role": user.role
        }
    )

    # Send response to frontend
    return {
        "message": "Login successful",
        "access_token": access_token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "full_name": user.full_name,
            "email": user.email,
            "role": user.role
        }
    }
