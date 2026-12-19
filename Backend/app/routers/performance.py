
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.employee import EmployeeProfile
from app.models.target import Target
from app.models.visit import FieldVisit
from app.models.user import User
from sqlalchemy import func
from app.schemas.performance import (
    EmployeePerformanceItem,
    EmployeePerformanceResponse,
)
from fastapi import HTTPException
from app.models.team import Team
from app.schemas.performance import (
    TeamMemberPerformance,
    TeamPerformanceResponse,
)

router = APIRouter(
    prefix="/performance",
    tags=["Performance Management"]
)


@router.get("/me", response_model=EmployeePerformanceResponse)
def get_my_performance(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee"))
):
    employee = (
        db.query(EmployeeProfile)
        .filter(
            EmployeeProfile.user_id == current_user.id,
            EmployeeProfile.is_active == True
        )
        .first()
    )

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Active employee profile not found"
        )

    targets = (
        db.query(Target)
        .filter(
            Target.assignment_type == "employee",
            Target.employee_id == employee.id,
            Target.is_active == True
        )
        .order_by(Target.start_date.desc())
        .all()
    )

    performance_items = []

    for target in targets:

        if target.metric == "visits":

            achieved = (
                db.query(FieldVisit)
                .filter(
                    FieldVisit.employee_user_id == current_user.id,
                    FieldVisit.status == "approved",
                    FieldVisit.visit_date >= target.start_date,
                    FieldVisit.visit_date <= target.end_date
                )
                .count()
            )

            target_value = Decimal(str(target.target_value))
            achieved_value = Decimal(achieved)

            remaining = max(
                target_value - achieved_value,
                Decimal("0")
            )

            percentage = float(
                (achieved_value / target_value) * 100
            ) if target_value > 0 else 0.0

            performance_items.append(
                EmployeePerformanceItem(
                    target_id=target.id,
                    target_name=target.name,
                    metric=target.metric,
                    target_value=target_value,
                    achieved_value=achieved_value,
                    remaining_value=remaining,
                    achievement_percentage=round(percentage, 2),
                    calculation_available=True,
                    message="Approved field visits calculated successfully"
                )
            )

        else:
            performance_items.append(
                EmployeePerformanceItem(
                    target_id=target.id,
                    target_name=target.name,
                    metric=target.metric,
                    target_value=Decimal(str(target.target_value)),
                    achieved_value=None,
                    remaining_value=None,
                    achievement_percentage=None,
                    calculation_available=False,
                    message="Achievement calculation is not yet implemented for this metric"
                )
            )

    return EmployeePerformanceResponse(
        employee_id=employee.id,
        employee_user_id=current_user.id,
        employee_name=current_user.full_name,
        total_targets=len(targets),
        performance=performance_items
    )

@router.get("/team", response_model=TeamPerformanceResponse)
def get_team_performance(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead"))
):
    # Find the team managed by the logged-in Team Lead
    team = (
        db.query(Team)
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active.is_(True)
        )
        .first()
    )

    if not team:
        raise HTTPException(
            status_code=404,
            detail="No active team found for this Team Lead"
        )

    # Get active employees belonging to this team
    employees = (
        db.query(EmployeeProfile, User)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            EmployeeProfile.team_id == team.id,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .order_by(EmployeeProfile.id)
        .all()
    )

    members = []

    for employee, employee_user in employees:

        # Find active targets assigned to this employee
        targets = (
            db.query(Target)
            .filter(
                Target.assignment_type == "employee",
                Target.employee_id == employee.id,
                Target.is_active.is_(True)
            )
            .order_by(Target.start_date.desc())
            .all()
        )

        performance_items = []

        for target in targets:

            if target.metric == "visits":
                achieved = (
                    db.query(FieldVisit)
                    .filter(
                        FieldVisit.employee_user_id == employee.user_id,
                        FieldVisit.status == "approved",
                        FieldVisit.visit_date >= target.start_date,
                        FieldVisit.visit_date <= target.end_date
                    )
                    .count()
                )

                target_value = Decimal(str(target.target_value))
                achieved_value = Decimal(achieved)

                remaining = max(
                    target_value - achieved_value,
                    Decimal("0")
                )

                percentage = (
                    float((achieved_value / target_value) * 100)
                    if target_value > 0 else 0.0
                )

                performance_items.append(
                    EmployeePerformanceItem(
                        target_id=target.id,
                        target_name=target.name,
                        metric=target.metric,
                        target_value=target_value,
                        achieved_value=achieved_value,
                        remaining_value=remaining,
                        achievement_percentage=round(percentage, 2),
                        calculation_available=True,
                        message="Approved field visits calculated successfully"
                    )
                )

            else:
                performance_items.append(
                    EmployeePerformanceItem(
                        target_id=target.id,
                        target_name=target.name,
                        metric=target.metric,
                        target_value=Decimal(str(target.target_value)),
                        achieved_value=None,
                        remaining_value=None,
                        achievement_percentage=None,
                        calculation_available=False,
                        message="Achievement calculation is not yet implemented for this metric"
                    )
                )

        members.append(
            TeamMemberPerformance(
                employee_id=employee.id,
                employee_user_id=employee.user_id,
                employee_code=employee.employee_code,
                employee_name=employee_user.full_name,
                total_targets=len(targets),
                performance=performance_items
            )
        )

    return TeamPerformanceResponse(
        team_id=team.id,
        team_name=team.team_name,
        team_lead_user_id=current_user.id,
        total_employees=len(members),
        members=members
    )


@router.get("/admin-summary")
def get_admin_performance_summary(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin"))
):
    # Active employee count
    total_employees = (
        db.query(func.count(EmployeeProfile.id))
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee"
        )
        .scalar()
    ) or 0

    # Active team count
    total_teams = (
        db.query(func.count(Team.id))
        .filter(Team.is_active.is_(True))
        .scalar()
    ) or 0

    # Active target count
    total_targets = (
        db.query(func.count(Target.id))
        .filter(Target.is_active.is_(True))
        .scalar()
    ) or 0

    # All approved field visits
    total_approved_visits = (
        db.query(func.count(FieldVisit.id))
        .join(EmployeeProfile, EmployeeProfile.user_id == FieldVisit.employee_user_id)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            FieldVisit.status == "approved",
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .scalar()
    ) or 0

    # Team-wise approved visit summary
    team_rows = (
        db.query(
            Team.id,
            Team.team_name,
            func.count(FieldVisit.id).label("approved_visits")
        )
        .outerjoin(
            EmployeeProfile,
            EmployeeProfile.team_id == Team.id
        )
        .outerjoin(User, User.id == EmployeeProfile.user_id)
        .outerjoin(
            FieldVisit,
            (FieldVisit.employee_user_id == EmployeeProfile.user_id)
            & (FieldVisit.status == "approved")
        )
        .filter(
            Team.is_active.is_(True),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .group_by(Team.id, Team.team_name)
        .order_by(Team.id)
        .all()
    )

    team_performance = [
        {
            "team_id": row.id,
            "team_name": row.team_name,
            "approved_visits": row.approved_visits
        }
        for row in team_rows
    ]

    return {
        "total_active_employees": total_employees,
        "total_active_teams": total_teams,
        "total_active_targets": total_targets,
        "total_approved_visits": total_approved_visits,
        "team_performance": team_performance
    }
