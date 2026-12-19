
from datetime import date
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.target import Target
from app.models.user import User
from app.models.team import Team
from app.models.visit import FieldVisit
from app.models.employee import EmployeeProfile
from app.services.notification_service import add_notification

from app.schemas.target import (
    TargetCreate,
    TargetUpdate,
    TargetResponse,
    TargetProgressResponse,
)

router = APIRouter(prefix="/targets", tags=["Target Management"])

admin_only = require_roles("admin")
employee_only = require_roles("employee")
team_lead_only = require_roles("team_lead")
all_roles = require_roles("admin", "employee", "team_lead")


def month_bounds(month: str):
    year, month_number = map(int, month.split("-"))
    start = date(year, month_number, 1)
    end = (
        date(year + 1, 1, 1)
        if month_number == 12
        else date(year, month_number + 1, 1)
    )
    return start, end


def get_employee(db: Session, user_id: int):
    return db.query(EmployeeProfile).join(
        User, User.id == EmployeeProfile.user_id
    ).filter(
        EmployeeProfile.user_id == user_id,
        EmployeeProfile.is_active.is_(True),
        User.is_active.is_(True),
        User.role == "employee",
    ).first()


def get_team_for_lead(db: Session, user_id: int):
    return db.query(Team).filter(
        Team.team_lead_user_id == user_id,
        Team.is_active == True
    ).first()


def get_target_or_404(db: Session, target_id: int):
    target = db.query(Target).filter(
        Target.id == target_id
    ).first()

    if not target:
        raise HTTPException(status_code=404, detail="Target not found")

    return target


def ensure_target_access(db: Session, target: Target, user: User):
    if user.role == "admin":
        return

    if user.role == "employee":
        employee = get_employee(db, user.id)

        if not employee:
            raise HTTPException(
                status_code=404,
                detail="Employee profile not found"
            )

        allowed = (
            target.assignment_type == "employee"
            and target.employee_id == employee.id
        ) or (
            target.assignment_type == "team"
            and target.team_id == employee.team_id
        )

        if not allowed:
            raise HTTPException(status_code=403, detail="Access denied")

        return

    if user.role == "team_lead":
        team = get_team_for_lead(db, user.id)

        if not team:
            raise HTTPException(
                status_code=404,
                detail="Team not found for this Team Lead"
            )

        if target.assignment_type == "team":
            allowed = target.team_id == team.id
        else:
            allowed = db.query(EmployeeProfile.id).join(
                User, User.id == EmployeeProfile.user_id
            ).filter(
                EmployeeProfile.id == target.employee_id,
                EmployeeProfile.team_id == team.id,
                EmployeeProfile.is_active.is_(True),
                User.is_active.is_(True),
                User.role == "employee",
            ).first() is not None

        if not allowed:
            raise HTTPException(status_code=403, detail="Access denied")

        return


def calculate_progress(db: Session, target: Target):
    if target.metric != "visits":
        return TargetProgressResponse(
            target_id=target.id,
            metric=target.metric,
            target_value=target.target_value,
            achieved_value=None,
            remaining_value=None,
            achievement_percentage=None,
            calculation_available=False,
            message=(
                "Progress calculation is not yet available for this metric. "
                "Its approved activity data source must be implemented."
            )
        )

    query = db.query(FieldVisit).filter(
        FieldVisit.status == "approved",
        FieldVisit.visit_date >= target.start_date,
        FieldVisit.visit_date <= target.end_date
    )

    if target.assignment_type == "employee":
        employee = db.query(EmployeeProfile).join(
            User, User.id == EmployeeProfile.user_id
        ).filter(
            EmployeeProfile.id == target.employee_id,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        ).first()

        if not employee:
            raise HTTPException(
                status_code=404,
                detail="Assigned employee not found"
            )

        query = query.filter(
            FieldVisit.employee_user_id == employee.user_id
        )

    else:
        employee_user_ids = db.query(
            EmployeeProfile.user_id
        ).join(User, User.id == EmployeeProfile.user_id).filter(
            EmployeeProfile.team_id == target.team_id,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )

        query = query.filter(
            FieldVisit.employee_user_id.in_(employee_user_ids)
        )

    achieved = Decimal(query.count())
    remaining = max(target.target_value - achieved, Decimal("0"))

    percentage = (
        float(achieved / target.target_value * 100)
        if target.target_value > 0
        else 0
    )

    return TargetProgressResponse(
        target_id=target.id,
        metric=target.metric,
        target_value=target.target_value,
        achieved_value=achieved,
        remaining_value=remaining,
        achievement_percentage=round(percentage, 2),
        calculation_available=True,
        message="Approved visits counted successfully"
    )


# Admin creates a target for an employee or team
@router.post(
    "",
    response_model=TargetResponse,
    status_code=201
)
def create_target(
    data: TargetCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(admin_only)
):
    if data.assignment_type == "employee":
        employee = db.query(EmployeeProfile).join(
            User, User.id == EmployeeProfile.user_id
        ).filter(
            EmployeeProfile.id == data.employee_id,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        ).first()

        if not employee:
            raise HTTPException(
                status_code=404,
                detail="Active employee not found"
            )

    if data.assignment_type == "team":
        team = db.query(Team).filter(
            Team.id == data.team_id,
            Team.is_active == True
        ).first()

        if not team:
            raise HTTPException(
                status_code=404,
                detail="Active team not found"
            )

    target = Target(
        **data.model_dump(),
        created_by=current_user.id
    )

    db.add(target)
    db.flush()

    # Identify employees receiving this target
    if target.assignment_type == "employee":
        recipient_ids = [target.employee_id]

    else:
        recipient_ids = [
            employee.id
            for employee in db.query(EmployeeProfile)
            .join(User, User.id == EmployeeProfile.user_id)
            .filter(
                EmployeeProfile.team_id == target.team_id,
                EmployeeProfile.is_active.is_(True),
                User.is_active.is_(True),
                User.role == "employee",
            )
            .all()
        ]

    for employee_id in recipient_ids:
        employee = (
            db.query(EmployeeProfile)
            .filter(EmployeeProfile.id == employee_id)
            .first()
        )

        if employee:
            add_notification(
                db=db,
                user_id=employee.user_id,
                title="New Target Assigned",
                message=f"A new target '{target.name}' has been assigned to you.",
                notification_type="target_assigned",
                related_entity_type="target",
                related_entity_id=target.id,
            )

    db.commit()
    db.refresh(target)

    return target


# Admin views all targets
@router.get("", response_model=list[TargetResponse])
def list_targets(
    is_active: bool | None = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(admin_only)
):
    query = db.query(Target)

    if is_active is not None:
        query = query.filter(Target.is_active == is_active)

    return query.order_by(
        Target.created_at.desc()
    ).offset(skip).limit(limit).all()


# Employee views their own targets
@router.get("/my", response_model=list[TargetResponse])
def my_targets(
    month: str | None = Query(default=None, pattern=r"^\d{4}-(0[1-9]|1[0-2])$"),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(employee_only)
):
    employee = get_employee(db, current_user.id)

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee profile not found"
        )

    query = db.query(Target).filter(
        Target.is_active.is_(True),
        (
            (Target.assignment_type == "employee")
            & (Target.employee_id == employee.id)
        ) | (
            (Target.assignment_type == "team")
            & (Target.team_id == employee.team_id)
        )
    )
    if month:
        month_start, month_end = month_bounds(month)
        query = query.filter(
            Target.start_date < month_end,
            Target.end_date >= month_start,
        )
    return query.order_by(Target.start_date.desc()).offset(skip).limit(limit).all()


# Team Lead views targets assigned to their team and employees
@router.get("/team", response_model=list[TargetResponse])
def team_targets(
    month: str | None = Query(default=None, pattern=r"^\d{4}-(0[1-9]|1[0-2])$"),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(team_lead_only)
):
    team = get_team_for_lead(db, current_user.id)

    if not team:
        raise HTTPException(
            status_code=404,
            detail="Team not found"
        )

    employee_ids = db.query(EmployeeProfile.id).join(
        User, User.id == EmployeeProfile.user_id
    ).filter(
        EmployeeProfile.team_id == team.id,
        EmployeeProfile.is_active.is_(True),
        User.is_active.is_(True),
        User.role == "employee",
    )

    query = db.query(Target).filter(
        Target.is_active.is_(True),
        (
            (Target.assignment_type == "team")
            & (Target.team_id == team.id)
        ) | (
            (Target.assignment_type == "employee")
            & (Target.employee_id.in_(employee_ids))
        )
    )
    if month:
        month_start, month_end = month_bounds(month)
        query = query.filter(
            Target.start_date < month_end,
            Target.end_date >= month_start,
        )
    return query.order_by(Target.start_date.desc()).offset(skip).limit(limit).all()


# Target achievement summary for the Team Lead and employee reporting flows.
# Only metrics with an implemented, approved data source are calculated.
@router.get("/achievement")
def get_target_achievement(
    team_id: int | None = Query(default=None, gt=0),
    employee_id: int | None = Query(default=None, gt=0),
    period: str | None = Query(default=None, pattern=r"^\\d{4}-(0[1-9]|1[0-2])$"),
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles),
):
    """Return visible target assignments and their currently supported progress.

    employee_id is an EmployeeProfile.id. Team targets are included alongside
    employee targets for the selected employee/team. Unsupported metrics are
    returned with calculation_available=false by calculate_progress().
    """
    selected_team_id = team_id
    selected_employee_id = employee_id

    if current_user.role == "employee":
        employee = get_employee(db, current_user.id)
        if not employee:
            raise HTTPException(status_code=404, detail="Employee profile not found")
        if employee_id is not None and employee_id != employee.id:
            raise HTTPException(status_code=403, detail="You can only view your own target achievement")
        if team_id is not None and team_id != employee.team_id:
            raise HTTPException(status_code=403, detail="You can only view your assigned team's targets")
        selected_employee_id = employee.id
        selected_team_id = employee.team_id

    elif current_user.role == "team_lead":
        team = get_team_for_lead(db, current_user.id)
        if not team:
            raise HTTPException(status_code=404, detail="Team not found for this Team Lead")
        if team_id is not None and team_id != team.id:
            raise HTTPException(status_code=403, detail="You can only view your assigned team's targets")
        selected_team_id = team.id
        if employee_id is not None:
            employee = db.query(EmployeeProfile).filter(
                EmployeeProfile.id == employee_id,
                EmployeeProfile.team_id == team.id,
                EmployeeProfile.is_active.is_(True),
            ).first()
            if not employee:
                raise HTTPException(status_code=404, detail="Employee not found in your team")

    elif employee_id is not None:
        employee = db.query(EmployeeProfile).filter(
            EmployeeProfile.id == employee_id,
            EmployeeProfile.is_active.is_(True),
        ).first()
        if not employee:
            raise HTTPException(status_code=404, detail="Active employee not found")
        if team_id is not None and employee.team_id != team_id:
            raise HTTPException(status_code=422, detail="Employee does not belong to the selected team")
        selected_team_id = employee.team_id

    query = db.query(Target).filter(Target.is_active.is_(True))

    if selected_employee_id is not None:
        query = query.filter(
            ((Target.assignment_type == "employee") & (Target.employee_id == selected_employee_id))
            | ((Target.assignment_type == "team") & (Target.team_id == selected_team_id))
        )
    elif selected_team_id is not None:
        employee_ids = db.query(EmployeeProfile.id).filter(
            EmployeeProfile.team_id == selected_team_id,
            EmployeeProfile.is_active.is_(True),
        )
        query = query.filter(
            ((Target.assignment_type == "team") & (Target.team_id == selected_team_id))
            | ((Target.assignment_type == "employee") & (Target.employee_id.in_(employee_ids)))
        )

    if period:
        period_start, period_end = month_bounds(period)
        query = query.filter(
            Target.start_date < period_end,
            Target.end_date >= period_start,
        )

    targets = query.order_by(Target.start_date.desc(), Target.id.desc()).all()
    items = []
    for target in targets:
        progress = calculate_progress(db, target)
        items.append({
            "target_id": target.id,
            "target_name": target.name,
            "assignment_type": target.assignment_type,
            "employee_id": target.employee_id,
            "team_id": target.team_id,
            "metric": target.metric,
            "target_value": progress.target_value,
            "achieved_value": progress.achieved_value,
            "remaining_value": progress.remaining_value,
            "achievement_percentage": progress.achievement_percentage,
            "calculation_available": progress.calculation_available,
            "message": progress.message,
            "start_date": target.start_date,
            "end_date": target.end_date,
        })

    return {
        "period": period,
        "team_id": selected_team_id,
        "employee_id": selected_employee_id,
        "total": len(items),
        "items": items,
    }


# Get one target with access control
@router.get("/{target_id}", response_model=TargetResponse)
def get_target(
    target_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles)
):
    target = get_target_or_404(db, target_id)
    ensure_target_access(db, target, current_user)
    return target


# Admin updates target details
@router.patch("/{target_id}", response_model=TargetResponse)
def update_target(
    target_id: int,
    data: TargetUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(admin_only)
):
    target = get_target_or_404(db, target_id)

    updates = data.model_dump(exclude_unset=True)

    if not updates:
        raise HTTPException(
            status_code=400,
            detail="Provide at least one field to update"
        )

    new_start = updates.get("start_date", target.start_date)
    new_end = updates.get("end_date", target.end_date)

    if new_start > new_end:
        raise HTTPException(
            status_code=400,
            detail="Start date cannot be after end date"
        )

    for field, value in updates.items():
        setattr(target, field, value)

    db.commit()
    db.refresh(target)

    return target


# View target progress
@router.get(
    "/{target_id}/progress",
    response_model=TargetProgressResponse
)
def target_progress(
    target_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles)
):
    target = get_target_or_404(db, target_id)
    ensure_target_access(db, target, current_user)

    return calculate_progress(db, target)
