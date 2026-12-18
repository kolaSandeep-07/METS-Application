from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.attendance import Attendance
from app.models.employee import EmployeeProfile
from app.models.team import Team
from app.models.user import User
from app.models.attendance_correction import AttendanceCorrectionRequest
from app.services.notification_service import add_notification
from app.schemas.attendance_correction import (
    AttendanceCorrectionCreate,
    AttendanceCorrectionReview,
    AttendanceCorrectionResponse,
)

router = APIRouter(prefix="/attendance/corrections", tags=["Attendance Corrections"])


def normalize_timestamp(value):
    if value is None:
        return None
    if value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc)


@router.post("", response_model=AttendanceCorrectionResponse, status_code=201)
def request_correction(
    data: AttendanceCorrectionCreate,
    db: Session = Depends(get_db),
    user: User = Depends(require_roles("employee")),
):
    profile = db.query(EmployeeProfile).filter(
        EmployeeProfile.user_id == user.id,
        EmployeeProfile.is_active.is_(True),
    ).first()
    if not profile:
        raise HTTPException(status_code=404, detail="Active employee profile not found")

    attendance = db.query(Attendance).filter(
        Attendance.id == data.attendance_id
    ).first()
    if not attendance:
        raise HTTPException(status_code=404, detail="Attendance record not found")
    if attendance.employee_id != profile.id:
        raise HTTPException(status_code=403, detail="You can only correct your own attendance")
    if not attendance.check_in:
        raise HTTPException(status_code=409, detail="Attendance has no check-in record to correct")

    pending = db.query(AttendanceCorrectionRequest.id).filter(
        AttendanceCorrectionRequest.attendance_id == attendance.id,
        AttendanceCorrectionRequest.status == "pending",
    ).first()
    if pending:
        raise HTTPException(status_code=409, detail="A correction request is already pending")

    corrected_in = normalize_timestamp(data.proposed_check_in or attendance.check_in)
    corrected_out = normalize_timestamp(data.proposed_check_out or attendance.check_out)
    if corrected_out is not None and corrected_out <= corrected_in:
        raise HTTPException(status_code=422, detail="Corrected check-out must be after check-in")

    correction = AttendanceCorrectionRequest(
        attendance_id=attendance.id,
        requested_by=user.id,
        proposed_check_in=data.proposed_check_in,
        proposed_check_out=data.proposed_check_out,
        reason=data.reason.strip(),
    )
    db.add(correction)
    db.flush()
    team = db.query(Team).filter(
        Team.id == profile.team_id,
        Team.is_active.is_(True),
    ).first() if profile.team_id else None
    if team and team.team_lead_user_id:
        add_notification(
            db=db,
            user_id=team.team_lead_user_id,
            title="Attendance correction requested",
            message=f"Employee submitted a correction request for attendance #{attendance.id}.",
            notification_type="attendance_correction_requested",
            related_entity_type="attendance_correction",
            related_entity_id=correction.id,
        )
    db.commit()
    db.refresh(correction)
    return correction


@router.get("/my", response_model=list[AttendanceCorrectionResponse])
def my_corrections(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    user: User = Depends(require_roles("employee")),
):
    profile = db.query(EmployeeProfile).filter(
        EmployeeProfile.user_id == user.id,
        EmployeeProfile.is_active.is_(True),
    ).first()
    if not profile:
        raise HTTPException(status_code=404, detail="Active employee profile not found")
    return (
        db.query(AttendanceCorrectionRequest)
        .join(Attendance, Attendance.id == AttendanceCorrectionRequest.attendance_id)
        .filter(Attendance.employee_id == profile.id)
        .order_by(AttendanceCorrectionRequest.created_at.desc())
        .offset(skip).limit(limit).all()
    )


@router.get("/team", response_model=list[AttendanceCorrectionResponse])
def team_corrections(
    status: str = Query("pending", pattern="^(pending|approved|rejected)$"),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    user: User = Depends(require_roles("team_lead")),
):
    query = (
        db.query(AttendanceCorrectionRequest)
        .join(Attendance, Attendance.id == AttendanceCorrectionRequest.attendance_id)
        .join(EmployeeProfile, EmployeeProfile.id == Attendance.employee_id)
        .join(Team, Team.id == EmployeeProfile.team_id)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            Team.team_lead_user_id == user.id,
            Team.is_active.is_(True),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
            AttendanceCorrectionRequest.status == status,
        )
    )
    return query.order_by(AttendanceCorrectionRequest.created_at.desc()).offset(skip).limit(limit).all()


@router.patch("/{request_id}/review", response_model=AttendanceCorrectionResponse)
def review_correction(
    request_id: int,
    data: AttendanceCorrectionReview,
    db: Session = Depends(get_db),
    user: User = Depends(require_roles("team_lead")),
):
    correction = (
        db.query(AttendanceCorrectionRequest)
        .join(Attendance, Attendance.id == AttendanceCorrectionRequest.attendance_id)
        .join(EmployeeProfile, EmployeeProfile.id == Attendance.employee_id)
        .join(Team, Team.id == EmployeeProfile.team_id)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            AttendanceCorrectionRequest.id == request_id,
            Team.team_lead_user_id == user.id,
            Team.is_active.is_(True),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .first()
    )
    if not correction:
        raise HTTPException(status_code=404, detail="Correction request not found in your team")
    if correction.status != "pending":
        raise HTTPException(status_code=409, detail="Correction request has already been reviewed")

    reason = data.reason.strip() if data.reason else None
    if data.decision == "rejected" and not reason:
        raise HTTPException(status_code=422, detail="A reason is required when rejecting a correction")

    attendance = db.query(Attendance).filter(Attendance.id == correction.attendance_id).first()
    if data.decision == "approved":
        new_check_in = normalize_timestamp(correction.proposed_check_in or attendance.check_in)
        new_check_out = normalize_timestamp(correction.proposed_check_out or attendance.check_out)
        if new_check_out is not None and new_check_out <= new_check_in:
            raise HTTPException(status_code=409, detail="Correction would make check-out earlier than check-in")
        attendance.check_in = new_check_in
        attendance.check_out = new_check_out
        attendance.approval_status = "approved"
        attendance.is_approved = True
        attendance.reviewed_by = user.id
        attendance.reviewed_at = datetime.now(timezone.utc)
        attendance.review_reason = "Attendance updated through approved correction request"

    correction.status = data.decision
    correction.reviewed_by = user.id
    correction.reviewed_at = datetime.now(timezone.utc)
    correction.review_reason = reason
    add_notification(
        db=db,
        user_id=correction.requested_by,
        title="Attendance correction reviewed",
        message=f"Your attendance correction request #{correction.id} was {data.decision}.",
        notification_type=f"attendance_correction_{data.decision}",
        related_entity_type="attendance_correction",
        related_entity_id=correction.id,
    )
    db.commit()
    db.refresh(correction)
    return correction


@router.get("/admin/all", response_model=list[AttendanceCorrectionResponse])
def admin_all_corrections(
    status: str | None = Query(default=None, pattern="^(pending|approved|rejected)$"),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    user: User = Depends(require_roles("admin")),
):
    """List attendance correction requests for the admin read-only dashboard."""
    query = db.query(AttendanceCorrectionRequest)
    if status:
        query = query.filter(AttendanceCorrectionRequest.status == status)
    return (
        query.order_by(AttendanceCorrectionRequest.created_at.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )
