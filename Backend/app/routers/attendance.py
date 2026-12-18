
from datetime import date, datetime, timezone
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.models.attendance import Attendance
from app.models.gps_tracking import TrackingSession
from app.core.face_verification import get_face_provider
from app.schemas.attendance import (
    AttendanceActionRequest,
    AttendanceResponse,
)

router = APIRouter(
    prefix="/attendance",
    tags=["Attendance"]
)


def get_employee_profile(db: Session, user_id: int):
    employee = (
        db.query(EmployeeProfile)
        .filter(
            EmployeeProfile.user_id == user_id,
            EmployeeProfile.is_active.is_(True)
        )
        .first()
    )

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee profile not found"
        )

    return employee


def get_active_tracking_session(
    db: Session,
    employee_id: int
):
    return (
        db.query(TrackingSession)
        .filter(
            TrackingSession.employee_id == employee_id,
            TrackingSession.is_active.is_(True)
        )
        .first()
    )


@router.post("/check-in", response_model=AttendanceResponse)
def check_in(
    request: AttendanceActionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee"))
):
    # Do not allow the legacy attendance endpoint to bypass mandatory face + liveness verification.
    # This raises HTTP 503 until a real provider is configured; no attendance is written.
    get_face_provider()
    employee = get_employee_profile(db, current_user.id)

    now = datetime.now(timezone.utc)
    today = datetime.now(
        ZoneInfo("Asia/Kolkata")
    ).date()

    attendance = (
        db.query(Attendance)
        .filter(
            Attendance.employee_id == employee.id,
            Attendance.attendance_date == today
        )
        .first()
    )

    if attendance:
        raise HTTPException(
            status_code=409,
            detail="Attendance already exists for today"
        )

    attendance = Attendance(
        employee_id=employee.id,
        attendance_date=today,
        check_in=now,
        check_in_latitude=request.latitude,
        check_in_longitude=request.longitude,
        check_in_photo_url=request.photo_url,
        is_approved=False
    )

    db.add(attendance)

    # Automatically start GPS tracking after check-in.
    active_session = get_active_tracking_session(
        db,
        employee.id
    )

    if not active_session:
        tracking_session = TrackingSession(
            employee_id=employee.id,
            is_active=True
        )
        db.add(tracking_session)

    try:
        db.commit()
        db.refresh(attendance)

    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="Attendance already exists for today"
        )

    return attendance



@router.post("/check-out", response_model=AttendanceResponse)
def check_out(
    request: AttendanceActionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee"))
):
    # Do not allow checkout to bypass mandatory face + liveness verification.
    get_face_provider()
    employee = get_employee_profile(db, current_user.id)

    today = datetime.now(
        ZoneInfo("Asia/Kolkata")
    ).date()

    attendance = (
        db.query(Attendance)
        .filter(
            Attendance.employee_id == employee.id,
            Attendance.attendance_date == today
        )
        .first()
    )

    if not attendance or not attendance.check_in:
        raise HTTPException(
            status_code=404,
            detail="Please check in before checking out"
        )

    now = datetime.now(timezone.utc)

    # Always stop an active GPS session during checkout,
    # including when attendance was already checked out.
    active_session = get_active_tracking_session(
        db,
        employee.id
    )

    if active_session:
        active_session.is_active = False
        active_session.stopped_at = now

    # If checkout was already completed, save GPS cleanup
    # before returning the conflict response.
    if attendance.check_out:
        db.commit()
        raise HTTPException(
            status_code=409,
            detail="You have already checked out today. GPS tracking has been stopped if it was active."
        )

    attendance.check_out = now
    attendance.check_out_latitude = request.latitude
    attendance.check_out_longitude = request.longitude
    attendance.check_out_photo_url = request.photo_url

    db.commit()
    db.refresh(attendance)

    return attendance



@router.get("", response_model=list[AttendanceResponse])
@router.get(
    "/my-history",
    response_model=list[AttendanceResponse]
)
def my_attendance_history(
    month: str | None = Query(
        default=None,
        pattern=r"^\\d{4}-(0[1-9]|1[0-2])$",
        description="Optional month filter in YYYY-MM format",
    ),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee"))
):
    employee = get_employee_profile(db, current_user.id)

    query = db.query(Attendance).filter(
        Attendance.employee_id == employee.id
    )

    if month:
        year, month_number = map(int, month.split("-"))
        month_start = date(year, month_number, 1)
        month_end = (
            date(year + 1, 1, 1)
            if month_number == 12
            else date(year, month_number + 1, 1)
        )
        query = query.filter(
            Attendance.attendance_date >= month_start,
            Attendance.attendance_date < month_end,
        )

    records = (
        query
        .order_by(Attendance.attendance_date.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )

    return records
