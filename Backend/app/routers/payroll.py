from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.employee import EmployeeProfile
from app.models.payroll import EmployeeSalaryAssignment, SalaryStructure
from app.models.user import User
from app.schemas.payroll import (
    SalaryAssignmentCreate, SalaryAssignmentResponse,
    SalaryStructureCreate, SalaryStructureResponse,
)

router = APIRouter(prefix="/payroll", tags=["Payroll"])
admin_only = require_roles("admin")


@router.post("/salary-structures", response_model=SalaryStructureResponse, status_code=201)
def create_salary_structure(
    data: SalaryStructureCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(admin_only),
):
    if db.query(SalaryStructure.id).filter(SalaryStructure.name == data.name).first():
        raise HTTPException(status_code=409, detail="Salary structure name already exists")
    structure = SalaryStructure(
        **data.model_dump(mode="json"),
        created_by=current_user.id,
    )
    db.add(structure)
    db.commit()
    db.refresh(structure)
    return structure


@router.get("/salary-structures", response_model=list[SalaryStructureResponse])
def list_salary_structures(
    active_only: bool = True,
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(admin_only),
):
    query = db.query(SalaryStructure)
    if active_only:
        query = query.filter(SalaryStructure.is_active.is_(True))
    return query.order_by(SalaryStructure.created_at.desc()).offset(skip).limit(limit).all()


@router.post("/salary-assignments", response_model=SalaryAssignmentResponse, status_code=201)
def assign_employee_salary(
    data: SalaryAssignmentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(admin_only),
):
    employee = (
        db.query(EmployeeProfile)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            EmployeeProfile.id == data.employee_id,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .first()
    )
    if not employee:
        raise HTTPException(status_code=404, detail="Active employee not found")

    structure = db.query(SalaryStructure).filter(
        SalaryStructure.id == data.salary_structure_id,
        SalaryStructure.is_active.is_(True),
    ).first()
    if not structure:
        raise HTTPException(status_code=404, detail="Active salary structure not found")

    # Overrides may only refer to components declared by the selected structure.
    allowed_component_codes = {
        component.get("code")
        for component in (structure.components or [])
        if isinstance(component, dict) and isinstance(component.get("code"), str)
    }
    unknown_component_codes = set(data.component_overrides) - allowed_component_codes
    if unknown_component_codes:
        raise HTTPException(
            status_code=422,
            detail={
                "message": "Salary overrides contain components not defined by the selected structure",
                "unknown_component_codes": sorted(unknown_component_codes),
            },
        )

    if data.effective_from < structure.effective_from or (
        structure.effective_to and
        (data.effective_to is None or data.effective_to > structure.effective_to)
    ):
        raise HTTPException(
            status_code=422,
            detail="Salary assignment dates must fall within the salary structure effective dates",
        )

    # Reject overlapping effective periods so one employee cannot have
    # two simultaneously applicable salary assignments.
    overlap = db.query(EmployeeSalaryAssignment.id).filter(
        EmployeeSalaryAssignment.employee_id == data.employee_id,
        EmployeeSalaryAssignment.effective_from <= (data.effective_to or date.max),
        (EmployeeSalaryAssignment.effective_to.is_(None)) |
        (EmployeeSalaryAssignment.effective_to >= data.effective_from),
    )
    if overlap.first():
        raise HTTPException(status_code=409, detail="An overlapping salary assignment already exists")

    assignment = EmployeeSalaryAssignment(
        **data.model_dump(mode="json"),
        created_by=current_user.id,
    )
    db.add(assignment)
    db.commit()
    db.refresh(assignment)
    return assignment


@router.get("/salary-assignments", response_model=list[SalaryAssignmentResponse])
def list_salary_assignments(
    employee_id: int | None = Query(default=None, gt=0),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(admin_only),
):
    query = db.query(EmployeeSalaryAssignment)
    if employee_id is not None:
        query = query.filter(EmployeeSalaryAssignment.employee_id == employee_id)
    return query.order_by(
        EmployeeSalaryAssignment.effective_from.desc(),
        EmployeeSalaryAssignment.id.desc(),
    ).offset(skip).limit(limit).all()
