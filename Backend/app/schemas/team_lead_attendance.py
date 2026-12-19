from datetime import date, datetime
from pydantic import BaseModel, ConfigDict


class TeamLeadAttendanceResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    team_lead_id: int
    attendance_date: date
    check_in: datetime | None = None
    check_out: datetime | None = None
    check_in_latitude: float | None = None
    check_in_longitude: float | None = None
    check_out_latitude: float | None = None
    check_out_longitude: float | None = None
    face_verified_at_check_in: bool
    face_verified_at_check_out: bool
    liveness_verified_at_check_in: bool
    liveness_verified_at_check_out: bool
    approval_status: str
    review_reason: str | None = None
