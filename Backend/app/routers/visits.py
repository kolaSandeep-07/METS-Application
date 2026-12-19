
from datetime import date, datetime, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.approval import VisitApprovalHistory
from app.models.employee import EmployeeProfile
from app.models.team import Team
from app.models.user import User
from app.models.visit import FieldVisit
from app.routers.customers import find_customer
from app.routers.retailers import find_retailer
from app.schemas.visit import VisitCreate, VisitUpdate, VisitResponse, VisitList
from app.services.notification_service import add_notification

router = APIRouter(prefix="/visits", tags=["Field Visits"])

employee_only = require_roles("employee")
any_role = require_roles("employee", "team_lead", "admin")

EDITABLE = ("draft", "rejected", "correction_requested")


def visible_visits(db: Session, user: User):
    query = db.query(FieldVisit)

    if user.role == "admin":
        return query

    if user.role == "team_lead":
        team_user_ids = (
            db.query(EmployeeProfile.user_id)
            .join(Team, EmployeeProfile.team_id == Team.id)
            .join(User, User.id == EmployeeProfile.user_id)
            .filter(
                Team.team_lead_user_id == user.id,
                Team.is_active.is_(True),
                EmployeeProfile.is_active.is_(True),
                User.is_active.is_(True),
                User.role == "employee",
            )
        )

        return query.filter(
            FieldVisit.employee_user_id.in_(team_user_ids),
            FieldVisit.status != "draft"
        )

    active_employee_user_ids = db.query(EmployeeProfile.user_id).filter(
        EmployeeProfile.user_id == user.id,
        EmployeeProfile.is_active.is_(True),
    )
    return query.filter(
        FieldVisit.employee_user_id == user.id,
        FieldVisit.employee_user_id.in_(active_employee_user_ids),
    )


def find_visit(visit_id: int, db: Session, user: User) -> FieldVisit:
    visit = (
        visible_visits(db, user)
        .filter(FieldVisit.id == visit_id)
        .first()
    )

    if not visit:
        raise HTTPException(status_code=404, detail="Visit not found")

    return visit


@router.post("", response_model=VisitResponse, status_code=201)
def create_visit(
    data: VisitCreate,
    db: Session = Depends(get_db),
    user: User = Depends(employee_only)
):
    if data.customer_id is not None:
        party = find_customer(data.customer_id, db, user)
    else:
        party = find_retailer(data.retailer_id, db, user)

    if not party.is_active:
        raise HTTPException(
            status_code=400,
            detail="Customer or retailer is inactive"
        )

    visit = FieldVisit(
        **data.model_dump(),
        employee_user_id=user.id
    )

    db.add(visit)
    db.commit()
    db.refresh(visit)

    return visit


@router.get("", response_model=VisitList)
def list_visits(
    status: Optional[
        Literal[
            "draft",
            "submitted",
            "approved",
            "rejected",
            "correction_requested"
        ]
    ] = None,
    from_date: Optional[date] = None,
    to_date: Optional[date] = None,
    customer_id: Optional[int] = None,
    retailer_id: Optional[int] = None,
    employee_user_id: Optional[int] = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User = Depends(any_role)
):
    if from_date and to_date and from_date > to_date:
        raise HTTPException(
            status_code=400,
            detail="from_date cannot be after to_date"
        )

    query = visible_visits(db, user)

    if status:
        query = query.filter(FieldVisit.status == status)

    if from_date:
        query = query.filter(FieldVisit.visit_date >= from_date)

    if to_date:
        query = query.filter(FieldVisit.visit_date <= to_date)

    if customer_id is not None:
        query = query.filter(FieldVisit.customer_id == customer_id)

    if retailer_id is not None:
        query = query.filter(FieldVisit.retailer_id == retailer_id)

    if employee_user_id is not None:
        query = query.filter(
            FieldVisit.employee_user_id == employee_user_id
        )

    total = query.count()

    items = (
        query.order_by(
            FieldVisit.visit_date.desc(),
            FieldVisit.id.desc()
        )
        .offset(skip)
        .limit(limit)
        .all()
    )

    return {"total": total, "items": items}


@router.get("/{visit_id}", response_model=VisitResponse)
def get_visit(
    visit_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(any_role)
):
    return find_visit(visit_id, db, user)


@router.put("/{visit_id}", response_model=VisitResponse)
@router.patch("/{visit_id}", response_model=VisitResponse)
def update_visit(
    visit_id: int,
    data: VisitUpdate,
    db: Session = Depends(get_db),
    user: User = Depends(employee_only)
):
    visit = find_visit(visit_id, db, user)

    if visit.status not in EDITABLE:
        raise HTTPException(
            status_code=409,
            detail=f"A {visit.status} visit cannot be edited"
        )

    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(visit, field, value)

    db.commit()
    db.refresh(visit)

    return visit


@router.post("/{visit_id}/submit", response_model=VisitResponse)
def submit_visit(
    visit_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(employee_only)
):
    visit = find_visit(visit_id, db, user)

    if visit.status not in EDITABLE:
        raise HTTPException(
            status_code=409,
            detail=f"Visit is already {visit.status}"
        )

    previous_status = visit.status
    action = (
        "submitted"
        if previous_status == "draft"
        else "resubmitted"
    )

    visit.status = "submitted"
    visit.submitted_at = datetime.now(timezone.utc)
    visit.reviewed_by = None
    visit.reviewed_at = None
    visit.rejection_reason = None

    # Record submission history
    db.add(
        VisitApprovalHistory(
            visit_id=visit.id,
            action=action,
            from_status=previous_status,
            to_status="submitted",
            actor_user_id=user.id
        )
    )

    # Find the employee's team
    employee = (
        db.query(EmployeeProfile)
        .filter(
            EmployeeProfile.user_id == user.id,
            EmployeeProfile.is_active.is_(True)
        )
        .first()
    )

    # Notify the Team Lead
    if employee and employee.team_id:
        team = (
            db.query(Team)
            .filter(
                Team.id == employee.team_id,
                Team.is_active.is_(True)
            )
            .first()
        )

        if team and team.team_lead_user_id:
            add_notification(
                db=db,
                user_id=team.team_lead_user_id,
                title="Visit Approval Required",
                message=(
                    f"Employee submitted visit #{visit.id} "
                    "for approval."
                ),
                notification_type="visit_submitted",
                related_entity_type="visit",
                related_entity_id=visit.id,
            )

    db.commit()
    db.refresh(visit)

    return visit
