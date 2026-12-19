from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.employee import EmployeeProfile
from app.models.retailer import Retailer
from app.models.team import Team
from app.models.user import User
from app.schemas.retailer import (
    RetailerCreate, RetailerUpdate, RetailerResponse, RetailerList
)

router = APIRouter(prefix="/retailers", tags=["Retailers"])

allowed_user = require_roles("employee", "team_lead", "admin")


def visible_retailers(db: Session, user: User):
    query = db.query(Retailer)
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
        return query.filter(or_(
            Retailer.created_by == user.id,
            Retailer.created_by.in_(team_user_ids)
        ))
    active_profile = db.query(EmployeeProfile.id).filter(
        EmployeeProfile.user_id == user.id,
        EmployeeProfile.is_active.is_(True),
    ).first()
    if not active_profile:
        raise HTTPException(status_code=403, detail="An active employee profile is required.")
    return query.filter(Retailer.created_by == user.id)


def find_retailer(retailer_id: int, db: Session, user: User) -> Retailer:
    retailer = visible_retailers(db, user).filter(Retailer.id == retailer_id).first()
    if not retailer:
        raise HTTPException(status_code=404, detail="Retailer not found")
    return retailer


def save(db: Session, retailer: Retailer) -> Retailer:
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Phone number already exists")
    db.refresh(retailer)
    return retailer


@router.post("", response_model=RetailerResponse, status_code=201)
def create_retailer(
    data: RetailerCreate,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    visible_retailers(db, user)  # enforce active employee profile
    retailer = Retailer(**data.model_dump(), created_by=user.id)
    db.add(retailer)
    return save(db, retailer)


@router.get("", response_model=RetailerList)
def list_retailers(
    search: Optional[str] = None,
    city: Optional[str] = None,
    is_active: bool = True,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    query = visible_retailers(db, user).filter(Retailer.is_active == is_active)
    if search:
        pattern = f"%{search.strip()}%"
        query = query.filter(or_(
            Retailer.shop_name.ilike(pattern),
            Retailer.owner_name.ilike(pattern),
            Retailer.phone.ilike(pattern)
        ))
    if city:
        query = query.filter(Retailer.city.ilike(city.strip()))
    total = query.count()
    items = query.order_by(Retailer.id.desc()).offset(skip).limit(limit).all()
    return {"total": total, "items": items}


@router.get("/{retailer_id}", response_model=RetailerResponse)
def get_retailer(
    retailer_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    return find_retailer(retailer_id, db, user)


@router.patch("/{retailer_id}", response_model=RetailerResponse)
def update_retailer(
    retailer_id: int,
    data: RetailerUpdate,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    retailer = find_retailer(retailer_id, db, user)
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(retailer, field, value)
    return save(db, retailer)


@router.delete("/{retailer_id}", response_model=RetailerResponse)
def deactivate_retailer(
    retailer_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    retailer = find_retailer(retailer_id, db, user)
    retailer.is_active = False
    return save(db, retailer)