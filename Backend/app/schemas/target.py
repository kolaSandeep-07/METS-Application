
from datetime import date, datetime
from decimal import Decimal
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, model_validator


TargetMetric = Literal[
    "visits",
    "qualified_leads",
    "meetings",
    "conversions",
    "revenue"
]

TargetPeriod = Literal[
    "daily",
    "weekly",
    "monthly",
    "quarterly",
    "custom"
]


class TargetCreate(BaseModel):
    name: str = Field(min_length=2, max_length=150)
    metric: TargetMetric
    target_value: Decimal = Field(gt=0, max_digits=14, decimal_places=2)

    assignment_type: Literal["employee", "team"]
    employee_id: Optional[int] = Field(default=None, gt=0)
    team_id: Optional[int] = Field(default=None, gt=0)

    period: TargetPeriod
    start_date: date
    end_date: date

    @model_validator(mode="after")
    def validate_assignment(self):
        if self.assignment_type == "employee":
            if self.employee_id is None or self.team_id is not None:
                raise ValueError(
                    "Employee assignment requires employee_id only"
                )

        if self.assignment_type == "team":
            if self.team_id is None or self.employee_id is not None:
                raise ValueError(
                    "Team assignment requires team_id only"
                )

        if self.start_date > self.end_date:
            raise ValueError("start_date cannot be after end_date")

        if self.period != "custom":
            if self.start_date == self.end_date and self.period != "daily":
                raise ValueError(
                    "Only daily targets can have a one-day date range"
                )

        return self


class TargetUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=150)
    target_value: Optional[Decimal] = Field(
        default=None, gt=0, max_digits=14, decimal_places=2
    )
    start_date: Optional[date] = None
    end_date: Optional[date] = None
    is_active: Optional[bool] = None


class TargetResponse(BaseModel):
    id: int
    name: str
    metric: str
    target_value: Decimal
    assignment_type: str
    employee_id: Optional[int]
    team_id: Optional[int]
    period: str
    start_date: date
    end_date: date
    is_active: bool
    created_by: int
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class TargetProgressResponse(BaseModel):
    target_id: int
    metric: str
    target_value: Decimal
    achieved_value: Optional[Decimal]
    remaining_value: Optional[Decimal]
    achievement_percentage: Optional[float]
    calculation_available: bool
    message: str
