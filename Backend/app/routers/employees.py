
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.models.team import Team
from app.schemas.employee import EmployeeProfileResponse, EmployeeSelfResponse
from sqlalchemy import Column, Integer, ForeignKey

router = APIRouter(
    prefix="/employees",
    tags=["Employees"]
)


@router.get(
    "/me",
    response_model=EmployeeSelfResponse
)
def get_my_employee_profile(
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_roles("employee")
    )
):
    employee = db.query(EmployeeProfile).filter(
        EmployeeProfile.user_id == current_user.id,
        EmployeeProfile.is_active.is_(True),
    ).first()

    if not employee:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Employee profile not found"
        )

    team = db.query(Team).filter(Team.id == employee.team_id).first()
    team_lead = (
        db.query(User)
        .filter(User.id == team.team_lead_user_id)
        .first()
        if team and team.team_lead_user_id else None
    )

    return {
        "id": employee.id,
        "user_id": current_user.id,
        "full_name": current_user.full_name,
        "email": current_user.email,
        "role": current_user.role,
        "employee_code": employee.employee_code,
        "mobile": employee.mobile,
        "date_of_joining": employee.date_of_joining,
        "territory": employee.territory,
        "shift_start": employee.shift_start,
        "shift_end": employee.shift_end,
        "team_id": employee.team_id,
        "team_name": team.team_name if team else None,
        "team_lead_name": team_lead.full_name if team_lead else None,
        "is_active": employee.is_active and current_user.is_active,
    }
