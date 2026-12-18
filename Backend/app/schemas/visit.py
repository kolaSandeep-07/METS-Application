from datetime import date, datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class VisitCreate(BaseModel):
    customer_id: Optional[int] = Field(default=None, gt=0)
    retailer_id: Optional[int] = Field(default=None, gt=0)
    visit_date: date
    purpose: str = Field(min_length=3, max_length=255)
    notes: Optional[str] = Field(default=None, max_length=2000)

    @model_validator(mode="after")
    def one_party(self):
        if (self.customer_id is None) == (self.retailer_id is None):
            raise ValueError("Provide either customer_id or retailer_id")
        return self


class VisitUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    visit_date: Optional[date] = None
    purpose: Optional[str] = Field(default=None, min_length=3, max_length=255)
    notes: Optional[str] = Field(default=None, max_length=2000)

    @field_validator("visit_date", "purpose")
    @classmethod
    def not_null(cls, value):
        if value is None:
            raise ValueError("This field cannot be null")
        return value


class VisitResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    employee_user_id: int
    customer_id: Optional[int]
    retailer_id: Optional[int]
    visit_date: date
    purpose: str
    notes: Optional[str]
    status: str
    submitted_at: Optional[datetime]
    reviewed_by: Optional[int]
    reviewed_at: Optional[datetime]
    rejection_reason: Optional[str]
    created_at: datetime
    updated_at: datetime


class VisitList(BaseModel):
    total: int
    items: list[VisitResponse]