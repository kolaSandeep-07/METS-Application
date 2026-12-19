from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.customer import Customer
from app.models.employee import EmployeeProfile
from app.models.team import Team
from app.models.user import User
from app.schemas.customer import (
    CustomerCreate, CustomerUpdate, CustomerResponse, CustomerList
)

router = APIRouter(prefix="/customers", tags=["Customers"])

allowed_user = require_roles("employee", "team_lead", "admin")


def visible_customers(db: Session, user: User):
    query = db.query(Customer)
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
            Customer.created_by == user.id,
            Customer.created_by.in_(team_user_ids)
        ))
    active_profile = db.query(EmployeeProfile.id).filter(
        EmployeeProfile.user_id == user.id,
        EmployeeProfile.is_active.is_(True),
    ).first()
    if not active_profile:
        raise HTTPException(status_code=403, detail="An active employee profile is required.")
    return query.filter(Customer.created_by == user.id)


def find_customer(customer_id: int, db: Session, user: User) -> Customer:
    customer = visible_customers(db, user).filter(Customer.id == customer_id).first()
    if not customer:
        raise HTTPException(status_code=404, detail="Customer not found")
    return customer


def save(db: Session, customer: Customer) -> Customer:
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Phone number already exists")
    db.refresh(customer)
    return customer


@router.post("", response_model=CustomerResponse, status_code=201)
def create_customer(
    data: CustomerCreate,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    visible_customers(db, user)  # enforce active employee profile
    customer = Customer(**data.model_dump(), created_by=user.id)
    db.add(customer)
    return save(db, customer)


@router.get("", response_model=CustomerList)
def list_customers(
    search: Optional[str] = None,
    city: Optional[str] = None,
    is_active: bool = True,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    query = visible_customers(db, user).filter(Customer.is_active == is_active)
    if search:
        pattern = f"%{search.strip()}%"
        query = query.filter(or_(
            Customer.name.ilike(pattern),
            Customer.phone.ilike(pattern),
            Customer.email.ilike(pattern)
        ))
    if city:
        query = query.filter(Customer.city.ilike(city.strip()))
    total = query.count()
    items = query.order_by(Customer.id.desc()).offset(skip).limit(limit).all()
    return {"total": total, "items": items}


@router.get("/{customer_id}", response_model=CustomerResponse)
def get_customer(
    customer_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    return find_customer(customer_id, db, user)


@router.patch("/{customer_id}", response_model=CustomerResponse)
def update_customer(
    customer_id: int,
    data: CustomerUpdate,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    customer = find_customer(customer_id, db, user)
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(customer, field, value)
    return save(db, customer)


@router.delete("/{customer_id}", response_model=CustomerResponse)
def deactivate_customer(
    customer_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(allowed_user)
):
    customer = find_customer(customer_id, db, user)
    customer.is_active = False
    return save(db, customer)