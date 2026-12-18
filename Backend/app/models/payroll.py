from sqlalchemy import (
    Boolean, CheckConstraint, Column, Date, DateTime, ForeignKey, Integer,
    JSON, Numeric, String, UniqueConstraint, func,
)
from app.database import Base


class SalaryStructure(Base):
    __tablename__ = "salary_structures"
    __table_args__ = (
        CheckConstraint("effective_from <= effective_to OR effective_to IS NULL",
                        name="ck_salary_structure_effective_dates"),
    )

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(120), nullable=False, unique=True)
    currency = Column(String(3), nullable=False, default="INR")
    components = Column(JSON, nullable=False, default=list)
    effective_from = Column(Date, nullable=False)
    effective_to = Column(Date, nullable=True)
    is_active = Column(Boolean, nullable=False, default=True)
    created_by = Column(Integer, ForeignKey("users.id"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class EmployeeSalaryAssignment(Base):
    __tablename__ = "employee_salary_assignments"
    __table_args__ = (
        CheckConstraint("base_salary >= 0", name="ck_employee_salary_nonnegative"),
        CheckConstraint("effective_from <= effective_to OR effective_to IS NULL",
                        name="ck_employee_salary_effective_dates"),
    )

    id = Column(Integer, primary_key=True, index=True)
    employee_id = Column(Integer, ForeignKey("employee_profiles.id", ondelete="CASCADE"),
                         nullable=False, index=True)
    salary_structure_id = Column(Integer, ForeignKey("salary_structures.id"),
                                 nullable=False, index=True)
    base_salary = Column(Numeric(14, 2), nullable=False)
    component_overrides = Column(JSON, nullable=False, default=dict)
    effective_from = Column(Date, nullable=False)
    effective_to = Column(Date, nullable=True)
    created_by = Column(Integer, ForeignKey("users.id"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)
