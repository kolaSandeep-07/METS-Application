
from fastapi import APIRouter, Depends, HTTPException, status, Query
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.team import Team
from app.schemas.team import TeamCreate, TeamResponse

from sqlalchemy.exc import IntegrityError

from app.models.employee import EmployeeProfile
from app.models.team_lead import TeamLeadProfile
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
    team_lead = db.query(User).join(
        TeamLeadProfile, TeamLeadProfile.user_id == User.id
    ).filter(
        User.id == team_data.team_lead_user_id,
        User.role == "team_lead",
        User.is_active.is_(True),
        TeamLeadProfile.is_active.is_(True),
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
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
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
        .offset(skip)
        .limit(limit)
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
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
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
        .offset(skip)
        .limit(limit)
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
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .scalar()
    ) or 0

    total_teams = (
        db.query(func.count(Team.id))
        .filter(Team.is_active.is_(True))
        .scalar()
    ) or 0

    employees_checked_in_today = (
        db.query(func.count(func.distinct(Attendance.employee_id)))
        .join(EmployeeProfile, EmployeeProfile.id == Attendance.employee_id)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            Attendance.attendance_date == today,
            Attendance.check_in.isnot(None),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .scalar()
    ) or 0

    pending_approvals = (
        db.query(func.count(Attendance.id))
        .join(EmployeeProfile, EmployeeProfile.id == Attendance.employee_id)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            Attendance.attendance_date == today,
            Attendance.check_in.isnot(None),
            Attendance.approval_status == "pending",
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
        )
        .scalar()
    ) or 0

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

    # Deactivate the linked login account as well; otherwise the employee
    # could continue authenticating even though the profile is inactive.
    linked_user = db.query(User).filter(User.id == employee.user_id).first()
    if linked_user:
        linked_user.is_active = False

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
                .filter(
                    Team.id == team_id,
                    Team.is_active.is_(True),
                )
                .first()
            )

            if not team:
                raise HTTPException(
                    status_code=404,
                    detail="Team not found",
                )

    # Validate email uniqueness before changing the linked login account.
    if "email" in update_data and update_data["email"]:
        duplicate_email = (
            db.query(User)
            .filter(
                User.email == update_data["email"],
                User.id != employee.user_id,
            )
            .first()
        )
        if duplicate_email:
            raise HTTPException(status_code=409, detail="Email is already registered")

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

    # Keep login access synchronized with the employee profile status.
    if "is_active" in update_data:
        user.is_active = update_data["is_active"]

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


class AdminTeamLeadCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8)
    team_lead_code: str = Field(min_length=1, max_length=30)
    mobile: Optional[str] = None


class AdminTeamUpdate(BaseModel):
    team_name: Optional[str] = Field(default=None, min_length=2, max_length=100)
    team_lead_user_id: Optional[int] = None
    territory: Optional[str] = None
    is_active: Optional[bool] = None


@router.post("/team-leads", status_code=status.HTTP_201_CREATED)
def create_team_lead(
    data: AdminTeamLeadCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    if db.query(User).filter(User.email == data.email).first():
        raise HTTPException(status_code=409, detail="Email is already registered.")
    if db.query(TeamLeadProfile).filter(
        TeamLeadProfile.team_lead_code == data.team_lead_code
    ).first():
        raise HTTPException(status_code=409, detail="Team Lead code already exists.")

    user = User(
        full_name=data.full_name,
        email=data.email,
        hashed_password=hash_password(data.password),
        role="team_lead",
        is_active=True,
    )
    db.add(user)
    try:
        db.flush()
        profile = TeamLeadProfile(
            user_id=user.id,
            team_lead_code=data.team_lead_code,
            mobile=data.mobile,
            is_active=True,
        )
        db.add(profile)
        db.commit()
        db.refresh(user)
        db.refresh(profile)
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Team Lead account conflicts with existing data.")

    return {
        "user_id": user.id,
        "profile_id": profile.id,
        "full_name": user.full_name,
        "email": user.email,
        "role": user.role,
        "team_lead_code": profile.team_lead_code,
        "mobile": profile.mobile,
        "is_active": profile.is_active,
    }


@router.get("/team-leads")
def list_team_leads(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    rows = (
        db.query(User, TeamLeadProfile, Team)
        .outerjoin(TeamLeadProfile, TeamLeadProfile.user_id == User.id)
        .outerjoin(Team, Team.team_lead_user_id == User.id)
        .filter(User.role == "team_lead")
        .order_by(User.id.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )
    return [
        {
            "user_id": user.id,
            "profile_id": profile.id if profile else None,
            "full_name": user.full_name,
            "email": user.email,
            "team_lead_code": profile.team_lead_code if profile else None,
            "mobile": profile.mobile if profile else None,
            "team_id": team.id if team else None,
            "team_name": team.team_name if team else None,
            "is_active": user.is_active and (profile.is_active if profile else True),
        }
        for user, profile, team in rows
    ]


@router.patch("/teams/{team_id}", response_model=TeamResponse)
def update_team(
    team_id: int,
    data: AdminTeamUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    team = db.query(Team).filter(Team.id == team_id).first()
    if not team:
        raise HTTPException(status_code=404, detail="Team not found.")

    updates = data.model_dump(exclude_unset=True)
    if not updates:
        raise HTTPException(status_code=400, detail="Provide at least one field to update.")

    if "team_name" in updates and updates["team_name"] != team.team_name:
        duplicate = db.query(Team).filter(
            Team.team_name == updates["team_name"],
            Team.id != team_id,
        ).first()
        if duplicate:
            raise HTTPException(status_code=409, detail="Team name already exists.")

    if "team_lead_user_id" in updates and updates["team_lead_user_id"] is not None:
        lead = db.query(User).join(
            TeamLeadProfile, TeamLeadProfile.user_id == User.id
        ).filter(
            User.id == updates["team_lead_user_id"],
            User.role == "team_lead",
            User.is_active.is_(True),
            TeamLeadProfile.is_active.is_(True),
        ).first()
        if not lead:
            raise HTTPException(status_code=404, detail="Active Team Lead account not found.")
        assigned = db.query(Team).filter(
            Team.team_lead_user_id == lead.id,
            Team.id != team_id,
        ).first()
        if assigned:
            raise HTTPException(status_code=409, detail="Team Lead already manages another team.")

    for field, value in updates.items():
        setattr(team, field, value)
    db.commit()
    db.refresh(team)
    return team


@router.patch("/teams/{team_id}/deactivate", response_model=TeamResponse)
def deactivate_team(
    team_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    team = db.query(Team).filter(Team.id == team_id).first()
    if not team:
        raise HTTPException(status_code=404, detail="Team not found.")
    if not team.is_active:
        raise HTTPException(status_code=409, detail="Team is already inactive.")
    team.is_active = False
    db.commit()
    db.refresh(team)
    return team
