from sqlalchemy import (
    Boolean, CheckConstraint, Column, Date, DateTime, ForeignKey, Integer,
    JSON, Numeric, String, Text, UniqueConstraint, func,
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


class PayrollPeriod(Base):
    __tablename__ = "payroll_periods"
    __table_args__ = (
        UniqueConstraint("period_start", "period_end", name="uq_payroll_period_dates"),
        CheckConstraint("period_start <= period_end", name="ck_payroll_period_dates"),
    )

    id = Column(Integer, primary_key=True, index=True)
    period_start = Column(Date, nullable=False)
    period_end = Column(Date, nullable=False)
    status = Column(String(20), nullable=False, default="draft", index=True)
    currency = Column(String(3), nullable=False, default="INR")
    calculation_summary = Column(JSON, nullable=False, default=dict)
    created_by = Column(Integer, ForeignKey("users.id"), nullable=False)
    approved_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    approved_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class PayrollRecord(Base):
    __tablename__ = "payroll_records"
    __table_args__ = (
        UniqueConstraint("payroll_period_id", "employee_id", name="uq_payroll_employee_period"),
        CheckConstraint("gross_pay >= 0", name="ck_payroll_gross_nonnegative"),
        CheckConstraint("net_pay >= 0", name="ck_payroll_net_nonnegative"),
    )

    id = Column(Integer, primary_key=True, index=True)
    payroll_period_id = Column(Integer, ForeignKey("payroll_periods.id", ondelete="CASCADE"),
                               nullable=False, index=True)
    employee_id = Column(Integer, ForeignKey("employee_profiles.id"), nullable=False, index=True)
    salary_assignment_id = Column(Integer, ForeignKey("employee_salary_assignments.id"), nullable=False)
    salary_snapshot = Column(JSON, nullable=False)
    attendance_snapshot = Column(JSON, nullable=False, default=dict)
    leave_snapshot = Column(JSON, nullable=False, default=dict)
    performance_snapshot = Column(JSON, nullable=False, default=dict)
    earnings = Column(JSON, nullable=False, default=dict)
    deductions = Column(JSON, nullable=False, default=dict)
    gross_pay = Column(Numeric(14, 2), nullable=False)
    net_pay = Column(Numeric(14, 2), nullable=False)
    verification_status = Column(String(20), nullable=False, default="pending", index=True)
    verified_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    verified_at = Column(DateTime(timezone=True), nullable=True)
    hold_reason = Column(Text, nullable=True)
    held_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    held_at = Column(DateTime(timezone=True), nullable=True)
    payment_status = Column(String(20), nullable=False, default="unpaid", index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class PayrollPayment(Base):
    __tablename__ = "payroll_payments"

    id = Column(Integer, primary_key=True, index=True)
    payroll_record_id = Column(Integer, ForeignKey("payroll_records.id"), nullable=False, index=True)
    amount = Column(Numeric(14, 2), nullable=False)
    payment_method = Column(String(40), nullable=False)
    payment_reference = Column(String(120), nullable=False, unique=True)
    paid_at = Column(DateTime(timezone=True), nullable=False)
    recorded_by = Column(Integer, ForeignKey("users.id"), nullable=False)
    status = Column(String(20), nullable=False, default="paid")
    reversal_reason = Column(Text, nullable=True)
    reversed_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    reversed_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)
