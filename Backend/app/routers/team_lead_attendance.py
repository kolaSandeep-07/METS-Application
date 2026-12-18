
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.attendance import Attendance
from app.models.employee import EmployeeProfile
from app.models.team import Team
from app.schemas.attendance import (
    AttendanceReviewRequest,
    AttendanceResponse,
)

router = APIRouter(
    prefix="/team-leads/attendance",
    tags=["Team Lead Attendance"],
)


@router.patch("/{attendance_id}/review", response_model=AttendanceResponse)
def review_attendance(
    attendance_id: int,
    request: AttendanceReviewRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead")),
):
    attendance = (
        db.query(Attendance)
        .join(
            EmployeeProfile,
            Attendance.employee_id == EmployeeProfile.id,
        )
        .join(
            Team,
            EmployeeProfile.team_id == Team.id,
        )
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            Attendance.id == attendance_id,
            Team.team_lead_user_id == current_user.id,
            Team.is_active.is_(True),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .first()
    )

    if not attendance:
        raise HTTPException(
            status_code=404,
            detail="Attendance not found for your team",
        )

    if attendance.approval_status != "pending":
        raise HTTPException(
            status_code=409,
            detail="Attendance has already been reviewed",
        )

    if request.decision == "rejected" and not (
        request.reason and request.reason.strip()
    ):
        raise HTTPException(
            status_code=400,
            detail="Reason is required when rejecting attendance",
        )

    attendance.approval_status = request.decision
    attendance.is_approved = request.decision == "approved"
    attendance.review_reason = (
        request.reason.strip()
        if request.decision == "rejected"
        else None
    )
    attendance.reviewed_by = current_user.id
    attendance.reviewed_at = datetime.now(timezone.utc)

    db.commit()
    db.refresh(attendance)

    return attendance
