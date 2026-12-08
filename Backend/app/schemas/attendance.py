
from datetime import date, datetime
from typing import Optional, Literal

from pydantic import BaseModel, Field, ConfigDict


class AttendanceActionRequest(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    photo_url: Optional[str] = None


class AttendanceResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    employee_id: int
    attendance_date: date
    check_in: Optional[datetime] = None
    check_out: Optional[datetime] = None
    check_in_latitude: Optional[float] = None
    check_in_longitude: Optional[float] = None
    check_out_latitude: Optional[float] = None
    check_out_longitude: Optional[float] = None
    check_in_photo_url: Optional[str] = None
    check_out_photo_url: Optional[str] = None
    is_approved: bool


class TeamAttendanceResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    attendance_id: int
    employee_id: int
    employee_code: str
    employee_name: str
    employee_email: str

    attendance_date: date
    check_in: Optional[datetime] = None
    check_out: Optional[datetime] = None

    check_in_latitude: Optional[float] = None
    check_in_longitude: Optional[float] = None
    check_out_latitude: Optional[float] = None
    check_out_longitude: Optional[float] = None

    is_approved: bool
    approval_status: str
    review_reason: Optional[str] = None
    reviewed_by: Optional[int] = None
    reviewed_at: Optional[datetime] = None


class AttendanceReviewRequest(BaseModel):
    decision: Literal["approved", "rejected"]
    reason: Optional[str] = Field(
        default=None,
        max_length=500
    )
class TeamAttendanceSummary(BaseModel):
    total_employees: int
    present_today: int
    pending_approvals: int
    approved_attendance: int
    rejected_attendance: int

class AdminAttendanceResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    attendance_id: int
    employee_id: int
    employee_code: str
    employee_name: str
    employee_email: str
    team_id: int
    team_name: str

    attendance_date: date
    check_in: Optional[datetime] = None
    check_out: Optional[datetime] = None

    check_in_latitude: Optional[float] = None
    check_in_longitude: Optional[float] = None
    check_out_latitude: Optional[float] = None
    check_out_longitude: Optional[float] = None

    is_approved: bool
    approval_status: str
    review_reason: Optional[str] = None
    reviewed_by: Optional[int] = None
    reviewed_at: Optional[datetime] = None
