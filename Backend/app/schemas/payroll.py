from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class SalaryComponent(BaseModel):
    code: str = Field(min_length=2, max_length=40, pattern=r"^[A-Z][A-Z0-9_]*$")
    name: str = Field(min_length=2, max_length=100)
    component_type: Literal["earning", "deduction"]
    calculation_type: Literal["fixed", "percentage"]
    value: Decimal = Field(ge=0, max_digits=14, decimal_places=2)
    percentage_of: str | None = Field(default=None, min_length=2, max_length=40)

    @model_validator(mode="after")
    def validate_percentage(self):
        if self.calculation_type == "percentage" and not self.percentage_of:
            raise ValueError("percentage_of is required for percentage components")
        if self.calculation_type == "fixed" and self.percentage_of is not None:
            raise ValueError("percentage_of is only valid for percentage components")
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

        if any(
            not re.fullmatch(r"[A-Z][A-Z0-9_]{1,39}", key)
            or amount < 0
            for key, amount in value.items()
        ):
            raise ValueError(
                "Override keys must be valid component codes and amounts non-negative"
            )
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
