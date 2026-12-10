
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.schemas.employee import EmployeeProfileResponse
from sqlalchemy import Column, Integer, ForeignKey

router = APIRouter(
    prefix="/employees",
    tags=["Employees"]
)


@router.get(
    "/me",
    response_model=EmployeeProfileResponse
)
def get_my_employee_profile(
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_roles("employee")
    )
):
    employee = db.query(EmployeeProfile).filter(
        EmployeeProfile.user_id == current_user.id
    ).first()

    if not employee:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Employee profile not found"
        )

    return employee
