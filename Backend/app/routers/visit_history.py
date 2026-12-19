from datetime import date
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.customer import Customer
from app.models.evidence import VisitEvidence
from app.models.retailer import Retailer
from app.models.user import User
from app.models.visit import FieldVisit
from app.routers.visits import visible_visits
from app.schemas.history import VisitHistoryList

router = APIRouter(prefix="/visit-history", tags=["Visit History"])

employee_only = require_roles("employee")
team_lead_only = require_roles("team_lead")

StatusFilter = Literal["draft", "submitted", "approved", "rejected", "correction_requested"]


def build_page(db: Session, query, skip: int, limit: int) -> dict:
    total = query.count()
    visits = (
        query.order_by(FieldVisit.visit_date.desc(), FieldVisit.id.desc())
        .offset(skip).limit(limit).all()
    )

    visit_ids = [v.id for v in visits]
    employee_ids = {v.employee_user_id for v in visits}
    customer_ids = {v.customer_id for v in visits if v.customer_id}
    retailer_ids = {v.retailer_id for v in visits if v.retailer_id}

    employees = {
        u.id: u.full_name
        for u in db.query(User).filter(User.id.in_(employee_ids)).all()
    }
    customers = {
        c.id: c.name
        for c in db.query(Customer).filter(Customer.id.in_(customer_ids)).all()
    }
    retailers = {
        r.id: r.shop_name
        for r in db.query(Retailer).filter(Retailer.id.in_(retailer_ids)).all()
    }
    evidence_counts = dict(
        db.query(VisitEvidence.visit_id, func.count(VisitEvidence.id))
        .filter(VisitEvidence.visit_id.in_(visit_ids))
        .group_by(VisitEvidence.visit_id)
        .all()
    )

    items = [
        {
            "id": v.id,
            "employee_user_id": v.employee_user_id,
            "employee_name": employees.get(v.employee_user_id),
            "customer_id": v.customer_id,
            "customer_name": customers.get(v.customer_id),
            "retailer_id": v.retailer_id,
            "retailer_name": retailers.get(v.retailer_id),
            "visit_date": v.visit_date,
            "purpose": v.purpose,
            "status": v.status,
            "submitted_at": v.submitted_at,
            "reviewed_at": v.reviewed_at,
            "rejection_reason": v.rejection_reason,
            "evidence_count": evidence_counts.get(v.id, 0),
        }
        for v in visits
    ]
    return {"total": total, "skip": skip, "limit": limit, "items": items}


def apply_filters(query, status, from_date, to_date, customer_id, retailer_id, employee_user_id=None):
    if from_date and to_date and from_date > to_date:
        raise HTTPException(status_code=400, detail="from_date cannot be after to_date")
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
        query = query.filter(FieldVisit.employee_user_id == employee_user_id)
    return query


@router.get("/me", response_model=VisitHistoryList)
def my_visit_history(
    status: Optional[StatusFilter] = None,
    from_date: Optional[date] = None,
    to_date: Optional[date] = None,
    customer_id: Optional[int] = None,
    retailer_id: Optional[int] = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User = Depends(employee_only)
):
    query = apply_filters(
        visible_visits(db, user), status, from_date, to_date, customer_id, retailer_id
    )
    return build_page(db, query, skip, limit)


@router.get("/team", response_model=VisitHistoryList)
def team_visit_history(
    status: Optional[StatusFilter] = None,
    from_date: Optional[date] = None,
    to_date: Optional[date] = None,
    customer_id: Optional[int] = None,
    retailer_id: Optional[int] = None,
    employee_user_id: Optional[int] = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User = Depends(team_lead_only)
):
    query = apply_filters(
        visible_visits(db, user), status, from_date, to_date,
        customer_id, retailer_id, employee_user_id
    )
    return build_page(db, query, skip, limit)