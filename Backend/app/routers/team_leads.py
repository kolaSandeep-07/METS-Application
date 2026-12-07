
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.team import Team
from app.models.employee import EmployeeProfile
from app.schemas.employee import TeamEmployeeResponse


router = APIRouter(
    prefix="/team-leads",
    tags=["Team Leads"]
)


@router.get(
    "/me/employees",
    response_model=list[TeamEmployeeResponse]
)
def get_my_team_employees(
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_roles("team_lead")
    )
):
    employees = (
        db.query(
            EmployeeProfile.id,
            EmployeeProfile.user_id,
            EmployeeProfile.employee_code,
            User.full_name,
            User.email,
            EmployeeProfile.mobile,
            EmployeeProfile.territory,
            EmployeeProfile.is_active
        )
        .join(
            User,
            User.id == EmployeeProfile.user_id
        )
        .join(
            Team,
            Team.id == EmployeeProfile.team_id
        )
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active == True,
            EmployeeProfile.is_active == True,
            User.is_active == True
        )
        .all()
    )

    return employees
