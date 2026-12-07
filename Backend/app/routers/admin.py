
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.team import Team
from app.schemas.team import TeamCreate, TeamResponse

from sqlalchemy.exc import IntegrityError

from app.models.employee import EmployeeProfile
from app.core.security import hash_password

from app.schemas.employee import (
    AdminEmployeeCreate,
    AdminEmployeeCreated,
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
