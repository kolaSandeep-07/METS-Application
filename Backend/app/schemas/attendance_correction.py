from datetime import datetime
from typing import Optional, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class AttendanceCorrectionCreate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)
    attendance_id: int = Field(gt=0)
    proposed_check_in: Optional[datetime] = None
    proposed_check_out: Optional[datetime] = None
    reason: str = Field(min_length=5, max_length=1000)

    @field_validator("proposed_check_in", "proposed_check_out")
    @classmethod
    def require_timezone(cls, value):
        if value is not None and value.tzinfo is None:
            raise ValueError("Timestamp must include a timezone offset")
        return value

    @model_validator(mode="after")
    def validate_change(self):
        if self.proposed_check_in is None and self.proposed_check_out is None:
            raise ValueError("Provide a corrected check-in or check-out time")
        if (
            self.proposed_check_in is not None
            and self.proposed_check_out is not None
            and self.proposed_check_out <= self.proposed_check_in
        ):
            raise ValueError("Corrected check-out must be after corrected check-in")
        return self


class AttendanceCorrectionReview(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)
    decision: Literal["approved", "rejected"]
    reason: Optional[str] = Field(default=None, max_length=1000)


class AttendanceCorrectionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    attendance_id: int
    requested_by: int
    proposed_check_in: Optional[datetime]
    proposed_check_out: Optional[datetime]
    reason: str
    status: str
    reviewed_by: Optional[int]
    reviewed_at: Optional[datetime]
    review_reason: Optional[str]
    created_at: datetime
