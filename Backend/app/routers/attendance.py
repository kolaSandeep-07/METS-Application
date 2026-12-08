
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from zoneinfo import ZoneInfo
from sqlalchemy.exc import IntegrityError

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.models.attendance import Attendance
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
    EmployeeProfile.is_active == True
)
        .first()
    )

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee profile not found"
        )

    return employee


@router.post("/check-in", response_model=AttendanceResponse)
def check_in(
    request: AttendanceActionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee"))
):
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

    if attendance.check_out:
        raise HTTPException(
            status_code=409,
            detail="You have already checked out today"
        )

    attendance.check_out = datetime.now(timezone.utc)
    attendance.check_out_latitude = request.latitude
    attendance.check_out_longitude = request.longitude
    attendance.check_out_photo_url = request.photo_url

    db.commit()
    db.refresh(attendance)

    return attendance


@router.get(
    "/my-history",
    response_model=list[AttendanceResponse],
)
def my_attendance_history(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    employee = get_employee_profile(db, current_user.id)

    records = (
        db.query(Attendance)
        .filter(
            Attendance.employee_id == employee.id
        )
        .order_by(
            Attendance.attendance_date.desc()
        )
        .limit(100)
        .all()
    )

    return records
