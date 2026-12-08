
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.team import Team
from app.schemas.team import TeamCreate, TeamResponse

from sqlalchemy.exc import IntegrityError

from app.models.employee import EmployeeProfile
from app.core.security import hash_password

from datetime import datetime
from zoneinfo import ZoneInfo
from sqlalchemy import func
from app.models.attendance import Attendance

from datetime import date
from typing import Optional

from fastapi import Query
from app.models.attendance import Attendance
from app.schemas.attendance import AdminAttendanceResponse

from app.schemas.employee import (
    AdminEmployeeCreate,
    AdminEmployeeCreated,
    TeamEmployeeResponse,
    AdminEmployeeUpdate
)

router = APIRouter(
    prefix="/admin",
    tags=["Admin"]
)


@router.post(
    "/teams",
    response_model=TeamResponse,
    status_code=status.HTTP_201_CREATED
)
def create_team(
    team_data: TeamCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin"))
):
    # Check whether the team name already exists
    existing_team = db.query(Team).filter(
        Team.team_name == team_data.team_name
    ).first()

    if existing_team:
        raise HTTPException(
            status_code=409,
            detail="A team with this name already exists."
        )

    # Validate the selected Team Lead
    team_lead = db.query(User).filter(
        User.id == team_data.team_lead_user_id,
        User.role == "team_lead",
        User.is_active == True
    ).first()

    if not team_lead:
        raise HTTPException(
            status_code=404,
            detail="Active Team Lead account not found."
        )

    # Check whether this Team Lead already manages a team
    assigned_team = db.query(Team).filter(
        Team.team_lead_user_id == team_lead.id
    ).first()

    if assigned_team:
        raise HTTPException(
            status_code=409,
            detail="This Team Lead is already assigned to a team."
        )

    new_team = Team(
        team_name=team_data.team_name,
        team_lead_user_id=team_lead.id,
        territory=team_data.territory
    )

    db.add(new_team)
    db.commit()
    db.refresh(new_team)

    return new_team


@router.post(
    "/employees",
    response_model=AdminEmployeeCreated,
    status_code=status.HTTP_201_CREATED,
)
def create_employee(
    employee_data: AdminEmployeeCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    # Check whether the email already exists
    existing_user = (
        db.query(User)
        .filter(User.email == employee_data.email)
        .first()
    )

    if existing_user:
        raise HTTPException(
            status_code=409,
            detail="An account with this email already exists.",
        )

    # Check whether the employee code already exists
    existing_employee = (
        db.query(EmployeeProfile)
        .filter(
            EmployeeProfile.employee_code
            == employee_data.employee_code
        )
        .first()
    )

    if existing_employee:
        raise HTTPException(
            status_code=409,
            detail="This employee code already exists.",
        )

    # Validate the assigned team
    team = (
        db.query(Team)
        .filter(
            Team.id == employee_data.team_id,
            Team.is_active == True,
        )
        .first()
    )

    if not team:
        raise HTTPException(
            status_code=404,
            detail="Active team not found.",
        )

    # Create the employee's login account
    new_user = User(
        full_name=employee_data.full_name,
        email=employee_data.email,
        hashed_password=hash_password(employee_data.password),
        role="employee",
        is_active=True,
    )

    db.add(new_user)

    try:
        # Save the user temporarily to generate its ID
        db.flush()

        # Create the employee profile linked to the user
        new_profile = EmployeeProfile(
            user_id=new_user.id,
            employee_code=employee_data.employee_code,
            mobile=employee_data.mobile,
            territory=employee_data.territory,
            team_id=team.id,
            is_active=True,
        )

        db.add(new_profile)

        # Save both records in one transaction
        db.commit()

        db.refresh(new_user)
        db.refresh(new_profile)

    except IntegrityError:
        db.rollback()

        raise HTTPException(
            status_code=409,
            detail="Employee account or profile conflicts with existing data.",
        )

    return AdminEmployeeCreated(
        user_id=new_user.id,
        full_name=new_user.full_name,
        email=new_user.email,
        role=new_user.role,
        employee_profile_id=new_profile.id,
        employee_code=new_profile.employee_code,
        team_id=new_profile.team_id,
    )
@router.get(
    "/teams",
    response_model=list[TeamResponse]
)
def get_all_teams(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    teams = (
        db.query(Team)
        .order_by(Team.id.desc())
        .all()
    )

    return teams

@router.get(
    "/employees",
    response_model=list[TeamEmployeeResponse]
)
def get_all_employees(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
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
            EmployeeProfile.is_active,
        )
        .join(
            User,
            User.id == EmployeeProfile.user_id
        )
        .order_by(EmployeeProfile.id.desc())
        .all()
    )

    return employees

@router.get(
    "/attendance",
    response_model=list[AdminAttendanceResponse]
)
def get_all_attendance(
    attendance_date: Optional[date] = Query(
        default=None,
        description="Filter by attendance date (YYYY-MM-DD)",
    ),
    team_id: Optional[int] = Query(
        default=None,
        description="Filter by team ID",
    ),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    query = (
        db.query(
            Attendance.id.label("attendance_id"),
            EmployeeProfile.id.label("employee_id"),
            EmployeeProfile.employee_code,
            User.full_name.label("employee_name"),
            User.email.label("employee_email"),
            Team.id.label("team_id"),
            Team.team_name,
            Attendance.attendance_date,
            Attendance.check_in,
            Attendance.check_out,
            Attendance.check_in_latitude,
            Attendance.check_in_longitude,
            Attendance.check_out_latitude,
            Attendance.check_out_longitude,
            Attendance.is_approved,
            Attendance.approval_status,
            Attendance.review_reason,
            Attendance.reviewed_by,
            Attendance.reviewed_at,
        )
        .join(
            EmployeeProfile,
            Attendance.employee_id == EmployeeProfile.id,
        )
        .join(
            User,
            EmployeeProfile.user_id == User.id,
        )
        .join(
            Team,
            EmployeeProfile.team_id == Team.id,
        )
    )

    if attendance_date:
        query = query.filter(
            Attendance.attendance_date == attendance_date
        )

    if team_id:
        query = query.filter(
            Team.id == team_id
        )

    return (
        query
        .order_by(Attendance.attendance_date.desc())
        .all()
    )
@router.get("/dashboard-summary")
def get_admin_dashboard_summary(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    today = datetime.now(
        ZoneInfo("Asia/Kolkata")
    ).date()

    total_employees = (
        db.query(func.count(EmployeeProfile.id))
        .scalar()
    )

    total_teams = (
        db.query(func.count(Team.id))
        .scalar()
    )

    employees_checked_in_today = (
        db.query(func.count(func.distinct(Attendance.employee_id)))
        .filter(Attendance.attendance_date == today)
        .scalar()
    )

    pending_approvals = (
        db.query(func.count(Attendance.id))
        .filter(Attendance.approval_status == "pending")
        .scalar()
    )

    return {
        "total_employees": total_employees,
        "total_teams": total_teams,
        "employees_checked_in_today": employees_checked_in_today,
        "pending_attendance_approvals": pending_approvals,
        "dashboard_date": today,
    }

@router.patch("/employees/{employee_id}/deactivate")
def deactivate_employee(
    employee_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    employee = (
        db.query(EmployeeProfile)
        .filter(EmployeeProfile.id == employee_id)
        .first()
    )

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee not found",
        )

    if not employee.is_active:
        raise HTTPException(
            status_code=400,
            detail="Employee is already inactive",
        )

    employee.is_active = False

    db.commit()
    db.refresh(employee)

    return {
        "message": "Employee deactivated successfully",
        "employee_id": employee.id,
        "employee_code": employee.employee_code,
        "is_active": employee.is_active,
    }
from app.schemas.employee import AdminEmployeeUpdate


@router.patch("/employees/{employee_id}")
def update_employee(
    employee_id: int,
    employee_data: AdminEmployeeUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    employee = (
        db.query(EmployeeProfile)
        .filter(EmployeeProfile.id == employee_id)
        .first()
    )

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee not found",
        )

    update_data = employee_data.model_dump(
        exclude_unset=True
    )

    if not update_data:
        raise HTTPException(
            status_code=400,
            detail="Provide at least one field to update",
        )

    # Validate team assignment
    if "team_id" in update_data:
        team_id = update_data["team_id"]

        if team_id is not None:
            team = (
                db.query(Team)
                .filter(Team.id == team_id)
                .first()
            )

            if not team:
                raise HTTPException(
                    status_code=404,
                    detail="Team not found",
                )

    # Validate mobile number uniqueness
    if "mobile" in update_data and update_data["mobile"]:
        existing_mobile = (
            db.query(EmployeeProfile)
            .filter(
                EmployeeProfile.mobile == update_data["mobile"],
                EmployeeProfile.id != employee_id,
            )
            .first()
        )

        if existing_mobile:
            raise HTTPException(
                status_code=400,
                detail="Mobile number already exists",
            )

    # Update user account fields
    user = (
        db.query(User)
        .filter(User.id == employee.user_id)
        .first()
    )

    if "full_name" in update_data:
        user.full_name = update_data.pop("full_name")

    if "email" in update_data:
        user.email = update_data.pop("email")

    # Update employee profile fields
    for field, value in update_data.items():
        setattr(employee, field, value)

    db.commit()
    db.refresh(employee)
    db.refresh(user)

    return {
        "message": "Employee updated successfully",
        "employee_id": employee.id,
        "employee_code": employee.employee_code,
        "full_name": user.full_name,
        "email": user.email,
        "team_id": employee.team_id,
        "mobile": employee.mobile,
        "territory": employee.territory,
        "is_active": employee.is_active,
    }
