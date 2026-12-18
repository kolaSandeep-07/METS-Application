
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from datetime import date
from typing import Optional

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.team import Team
from app.models.employee import EmployeeProfile
from app.models.attendance import Attendance
from app.schemas.employee import TeamEmployeeResponse
from app.schemas.attendance import TeamAttendanceResponse

from app.schemas.attendance import TeamAttendanceSummary
from sqlalchemy import func
from datetime import datetime
from zoneinfo import ZoneInfo

from fastapi import HTTPException

router = APIRouter(
    prefix="/team-leads",
    tags=["Team Leads"]
)


# Get employees assigned to the current Team Lead
@router.get(
    "/me/employees",
    response_model=list[TeamEmployeeResponse]
)
def get_my_team_employees(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_roles("team_lead")
    )
):
    employees = (
        db.query(
            EmployeeProfile.id,
            EmployeeProfile.user_id,
            EmployeeProfile.employee_code,
            User.full_name,
            User.email,
            EmployeeProfile.mobile,
            EmployeeProfile.territory,
            EmployeeProfile.is_active
        )
        .join(
            User,
            User.id == EmployeeProfile.user_id
        )
        .join(
            Team,
            Team.id == EmployeeProfile.team_id
        )
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active == True,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .order_by(EmployeeProfile.id.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )

    return employees


# Get attendance records for the current Team Lead's team
@router.get(
    "/attendance",
    response_model=list[TeamAttendanceResponse],
)
def get_team_attendance(
    attendance_date: Optional[date] = Query(
        default=None,
        description="Filter attendance by date (YYYY-MM-DD)",
    ),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_roles("team_lead")
    ),
):
    query = (
        db.query(
            Attendance.id.label("attendance_id"),
            EmployeeProfile.id.label("employee_id"),
            EmployeeProfile.employee_code,
            User.full_name.label("employee_name"),
            User.email.label("employee_email"),
            Attendance.attendance_date,
            Attendance.check_in,
            Attendance.check_out,
            Attendance.check_in_latitude,
            Attendance.check_in_longitude,
            Attendance.check_out_latitude,
            Attendance.check_out_longitude,
            Attendance.is_approved,
            Attendance.approval_status,
            Attendance.review_reason,
            Attendance.reviewed_by,
            Attendance.reviewed_at
        )
        .join(
            EmployeeProfile,
            Attendance.employee_id == EmployeeProfile.id,
        )
        .join(
            User,
            EmployeeProfile.user_id == User.id,
        )
        .join(
            Team,
            EmployeeProfile.team_id == Team.id,
        )
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active == True,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
    )

    if attendance_date:
        query = query.filter(
            Attendance.attendance_date == attendance_date
        )

    records = (
        query
        .order_by(Attendance.attendance_date.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )

    return records

@router.get(
    "/attendance-summary",
    response_model=TeamAttendanceSummary,
)
def get_team_attendance_summary(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead")),
):
    today = datetime.now(ZoneInfo("Asia/Kolkata")).date()

    # Count active employees assigned to this Team Lead
    total_employees = (
        db.query(func.count(EmployeeProfile.id))
        .join(
            Team,
            EmployeeProfile.team_id == Team.id,
        )
        .join(
            User,
            EmployeeProfile.user_id == User.id,
        )
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active == True,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .scalar()
    )

    # Aggregate today's attendance in SQL instead of loading every row.
    attendance_counts = (
        db.query(
            func.count(Attendance.id).label("present_today"),
            func.count(Attendance.id)
            .filter(Attendance.approval_status == "pending")
            .label("pending_approvals"),
            func.count(Attendance.id)
            .filter(Attendance.approval_status == "approved")
            .label("approved_attendance"),
            func.count(Attendance.id)
            .filter(Attendance.approval_status == "rejected")
            .label("rejected_attendance"),
        )
        .join(EmployeeProfile, Attendance.employee_id == EmployeeProfile.id)
        .join(Team, EmployeeProfile.team_id == Team.id)
        .join(User, EmployeeProfile.user_id == User.id)
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active.is_(True),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
            Attendance.attendance_date == today,
            Attendance.check_in.isnot(None),
        )
        .one()
    )

    return {
        "total_employees": total_employees or 0,
        "present_today": attendance_counts.present_today,
        "pending_approvals": attendance_counts.pending_approvals,
        "approved_attendance": attendance_counts.approved_attendance,
        "rejected_attendance": attendance_counts.rejected_attendance,
    }

@router.get(
    "/employees/{employee_id}/attendance-history",
    response_model=list[TeamAttendanceResponse],
)
def get_employee_attendance_history(
    employee_id: int,
    start_date: Optional[date] = Query(
        default=None,
        description="Start date (YYYY-MM-DD)",
    ),
    end_date: Optional[date] = Query(
        default=None,
        description="End date (YYYY-MM-DD)",
    ),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead")),
):
    if start_date and end_date and start_date > end_date:
        raise HTTPException(
            status_code=400,
            detail="Start date cannot be after end date",
        )

    query = (
        db.query(
            Attendance.id.label("attendance_id"),
            EmployeeProfile.id.label("employee_id"),
            EmployeeProfile.employee_code,
            User.full_name.label("employee_name"),
            User.email.label("employee_email"),
            Attendance.attendance_date,
            Attendance.check_in,
            Attendance.check_out,
            Attendance.check_in_latitude,
            Attendance.check_in_longitude,
            Attendance.check_out_latitude,
            Attendance.check_out_longitude,
            Attendance.is_approved,
            Attendance.approval_status,
            Attendance.review_reason,
            Attendance.reviewed_by,
            Attendance.reviewed_at,
        )
        .join(
            EmployeeProfile,
            Attendance.employee_id == EmployeeProfile.id,
        )
        .join(
            User,
            EmployeeProfile.user_id == User.id,
        )
        .join(
            Team,
            EmployeeProfile.team_id == Team.id,
        )
        .filter(
            EmployeeProfile.id == employee_id,
            Team.team_lead_user_id == current_user.id,
            Team.is_active.is_(True),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
    )

    if start_date:
        query = query.filter(
            Attendance.attendance_date >= start_date
        )

    if end_date:
        query = query.filter(
            Attendance.attendance_date <= end_date
        )

    return (
        query
        .order_by(Attendance.attendance_date.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )


