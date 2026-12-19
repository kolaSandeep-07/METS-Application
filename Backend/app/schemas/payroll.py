from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class SalaryComponent(BaseModel):
    code: str = Field(min_length=2, max_length=40, pattern=r"^[A-Z][A-Z0-9_]*$")
    name: str = Field(min_length=2, max_length=100)
    component_type: Literal["earning", "deduction", "incentive"]
    calculation_type: Literal["fixed", "percentage"]
    value: Decimal = Field(ge=0, max_digits=14, decimal_places=2)
    percentage_of: str | None = Field(default=None, min_length=2, max_length=40)
    eligibility: dict | None = None
    cap_amount: Decimal | None = Field(default=None, ge=0, max_digits=14, decimal_places=2)

    @model_validator(mode="after")
    def validate_component(self):
        if self.calculation_type == "percentage" and not self.percentage_of:
            raise ValueError("percentage_of is required for percentage components")
        if self.calculation_type == "fixed" and self.percentage_of is not None:
            raise ValueError("percentage_of is only valid for percentage components")
        if self.component_type == "incentive":
            if not isinstance(self.eligibility, dict):
                raise ValueError("Incentive components require an explicit eligibility rule")
            metric = self.eligibility.get("metric")
            threshold = self.eligibility.get("minimum_achievement_percentage")
            if not isinstance(metric, str) or not metric.strip():
                raise ValueError("Incentive eligibility requires a metric")
            if not isinstance(threshold, (int, float)) or not 0 <= threshold <= 1000:
                raise ValueError("Incentive eligibility requires a valid achievement threshold")
        elif self.eligibility is not None:
            raise ValueError("eligibility is only valid for incentive components")
        return self


class SalaryStructureCreate(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    currency: str = Field(default="INR", min_length=3, max_length=3, pattern=r"^[A-Z]{3}$")
    components: list[SalaryComponent] = Field(default_factory=list, max_length=50)
    effective_from: date
    effective_to: date | None = None

    @model_validator(mode="after")
    def validate_dates_and_codes(self):
        if self.effective_to and self.effective_to < self.effective_from:
            raise ValueError("effective_to cannot be before effective_from")
        codes = [component.code for component in self.components]
        if len(codes) != len(set(codes)):
            raise ValueError("Salary component codes must be unique")
        return self


class SalaryStructureResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str
    currency: str
    components: list[dict]
    effective_from: date
    effective_to: date | None
    is_active: bool
    created_by: int
    created_at: datetime


class SalaryAssignmentCreate(BaseModel):
    employee_id: int = Field(gt=0)
    salary_structure_id: int = Field(gt=0)
    base_salary: Decimal = Field(ge=0, max_digits=14, decimal_places=2)
    component_overrides: dict[str, Decimal] = Field(default_factory=dict)
    effective_from: date
    effective_to: date | None = None

    @field_validator("component_overrides")
    @classmethod
    def validate_override_values(cls, value):
        import re
        if any(not re.fullmatch(r"[A-Z][A-Z0-9_]{1,39}", key) or amount < 0
               for key, amount in value.items()):
            raise ValueError("Override keys must be valid component codes and amounts non-negative")
        return value

    @model_validator(mode="after")
    def validate_dates(self):
        if self.effective_to and self.effective_to < self.effective_from:
            raise ValueError("effective_to cannot be before effective_from")
        return self


class SalaryAssignmentResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    employee_id: int
    salary_structure_id: int
    base_salary: Decimal
    component_overrides: dict
    effective_from: date
    effective_to: date | None
    created_by: int
    created_at: datetime


class PayrollPeriodCreate(BaseModel):
    period_start: date
    period_end: date

    @model_validator(mode="after")
    def validate_dates(self):
        if self.period_end < self.period_start:
            raise ValueError("period_end cannot be before period_start")
        if (self.period_end - self.period_start).days > 45:
            raise ValueError("A payroll period cannot exceed 46 days")
        return self


class PayrollHoldRequest(BaseModel):
    reason: str = Field(min_length=3, max_length=500)


class PayrollPaymentCreate(BaseModel):
    amount: Decimal = Field(gt=0, max_digits=14, decimal_places=2)
    payment_method: str = Field(min_length=2, max_length=40)
    payment_reference: str = Field(min_length=3, max_length=120)
    paid_at: datetime

    @field_validator("paid_at")
    @classmethod
    def require_timezone(cls, value):
        if value.tzinfo is None:
            raise ValueError("paid_at must include a timezone")
        return value


class PayrollReversalRequest(BaseModel):
    reason: str = Field(min_length=3, max_length=500)


class PayrollPeriodResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    period_start: date
    period_end: date
    status: str
    currency: str
    calculation_summary: dict
    created_by: int
    approved_by: int | None
    approved_at: datetime | None
    created_at: datetime


class PayrollRecordResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    payroll_period_id: int
    employee_id: int
    salary_assignment_id: int
    salary_snapshot: dict
    attendance_snapshot: dict
    leave_snapshot: dict
    performance_snapshot: dict
    earnings: dict
    deductions: dict
    gross_pay: Decimal
    net_pay: Decimal
    verification_status: str
    verified_by: int | None
    verified_at: datetime | None
    hold_reason: str | None
    held_by: int | None
    held_at: datetime | None
    payment_status: str
    created_at: datetime
    period_start: date | None = None
    period_end: date | None = None


class PayrollPaymentResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    payroll_record_id: int
    amount: Decimal
    payment_method: str
    payment_reference: str
    paid_at: datetime
    recorded_by: int
    status: str
    reversal_reason: str | None
    reversed_by: int | None
    reversed_at: datetime | None
    created_at: datetime


class PayrollVerificationResponse(BaseModel):
    """Team Lead sees only the inputs required to verify team performance."""
    model_config = ConfigDict(from_attributes=True)
    id: int
    payroll_period_id: int
    employee_id: int
    attendance_snapshot: dict
    leave_snapshot: dict
    performance_snapshot: dict
    verification_status: str
    verified_by: int | None
    verified_at: datetime | None
    created_at: datetime
