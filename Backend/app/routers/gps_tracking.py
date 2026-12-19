from datetime import datetime, timezone
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from sqlalchemy import func

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.models.team import Team
from app.models.gps_tracking import TrackingSession, GPSLocation
from app.models.attendance import Attendance

from app.schemas.gps_tracking import (
    GPSLocationRequest,
    GPSLocationResponse,
    TrackingSessionResponse,
    LiveTrackingResponse,
    TrackingHistoryResponse,
)

router = APIRouter(
    prefix="/tracking",
    tags=["GPS Tracking"],
)


def get_employee(db: Session, user_id: int):
    employee = (
        db.query(EmployeeProfile)
        .filter(
            EmployeeProfile.user_id == user_id,
            EmployeeProfile.is_active.is_(True),
        )
        .first()
    )

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Active employee profile not found",
        )

    return employee


def require_active_attendance(db: Session, employee_id: int):
    """GPS collection is allowed only during an active attendance shift."""
    work_date = datetime.now(ZoneInfo("Asia/Kolkata")).date()
    attendance = (
        db.query(Attendance)
        .filter(
            Attendance.employee_id == employee_id,
            Attendance.attendance_date == work_date,
            Attendance.check_in.isnot(None),
            Attendance.check_out.is_(None),
        )
        .first()
    )
    if not attendance:
        raise HTTPException(
            status_code=409,
            detail="Active attendance is required before GPS tracking can start or continue.",
        )
    return attendance


def get_visible_employee(
    db: Session,
    current_user: User,
    employee_id: int,
):
    employee = (
        db.query(EmployeeProfile)
        .filter(
            EmployeeProfile.id == employee_id,
            EmployeeProfile.is_active.is_(True),
        )
        .first()
    )

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee not found",
        )

    employee_user = db.query(User).filter(
        User.id == employee.user_id,
        User.is_active.is_(True),
        User.role == "employee",
    ).first()
    if employee_user is None:
        raise HTTPException(status_code=404, detail="Active employee account not found")

    if current_user.role == "employee":
        if employee.user_id != current_user.id:
            raise HTTPException(
                status_code=403,
                detail="You can only access your own tracking data",
            )

    elif current_user.role == "team_lead":
        assigned = (
            db.query(Team)
            .filter(
                Team.id == employee.team_id,
                Team.team_lead_user_id == current_user.id,
                Team.is_active.is_(True),
            )
            .first()
        )

        if not assigned:
            raise HTTPException(
                status_code=403,
                detail="Employee does not belong to your team",
            )

    return employee


@router.post(
    "/start",
    response_model=TrackingSessionResponse,
)
def start_tracking(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    employee = get_employee(db, current_user.id)
    require_active_attendance(db, employee.id)

    active_session = (
        db.query(TrackingSession)
        .filter(
            TrackingSession.employee_id == employee.id,
            TrackingSession.is_active.is_(True),
        )
        .first()
    )

    # Attendance check-in may create the GPS session automatically. Make
    # this endpoint safe to call afterward (or retry after a network timeout)
    # by returning the existing active session instead of a false conflict.
    if active_session:
        return active_session

    session = TrackingSession(
        employee_id=employee.id,
        is_active=True,
    )

    db.add(session)
    db.commit()
    db.refresh(session)

    return session


@router.post(
    "/location",
    response_model=GPSLocationResponse,
)
def update_location(
    request: GPSLocationRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    employee = get_employee(db, current_user.id)
    require_active_attendance(db, employee.id)

    active_session = (
        db.query(TrackingSession)
        .filter(
            TrackingSession.employee_id == employee.id,
            TrackingSession.is_active.is_(True),
        )
        .first()
    )

    if not active_session:
        raise HTTPException(
            status_code=409,
            detail="Start GPS tracking before sending locations",
        )

    recorded_at = request.recorded_at or datetime.now(timezone.utc)

    if recorded_at.tzinfo is None:
        recorded_at = recorded_at.replace(tzinfo=timezone.utc)

    location = GPSLocation(
        session_id=active_session.id,
        latitude=request.latitude,
        longitude=request.longitude,
        accuracy=request.accuracy,
        speed=request.speed,
        recorded_at=recorded_at,
    )

    db.add(location)
    db.commit()
    db.refresh(location)

    return location


@router.post(
    "/stop",
    response_model=TrackingSessionResponse,
)
def stop_tracking(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    employee = get_employee(db, current_user.id)

    active_session = (
        db.query(TrackingSession)
        .filter(
            TrackingSession.employee_id == employee.id,
            TrackingSession.is_active.is_(True),
        )
        .first()
    )

    if not active_session:
        raise HTTPException(
            status_code=404,
            detail="No active GPS tracking session found",
        )

    active_session.is_active = False
    active_session.stopped_at = datetime.now(timezone.utc)

    db.commit()
    db.refresh(active_session)

    return active_session


@router.get(
    "/live",
    response_model=list[LiveTrackingResponse],
)
def get_live_tracking(
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_roles("team_lead", "admin")
    ),
):
    latest_locations = (
        db.query(
            GPSLocation.session_id,
            func.max(GPSLocation.recorded_at).label("latest_time"),
        )
        .group_by(GPSLocation.session_id)
        .subquery()
    )

    query = (
        db.query(
            EmployeeProfile.id.label("employee_id"),
            User.full_name.label("employee_name"),
            TrackingSession.id.label("session_id"),
            GPSLocation.latitude,
            GPSLocation.longitude,
            GPSLocation.accuracy,
            GPSLocation.speed,
            GPSLocation.recorded_at,
        )
        .join(
            TrackingSession,
            TrackingSession.employee_id == EmployeeProfile.id,
        )
        .join(
            GPSLocation,
            GPSLocation.session_id == TrackingSession.id,
        )
        .join(
            latest_locations,
            (latest_locations.c.session_id == GPSLocation.session_id)
            & (latest_locations.c.latest_time == GPSLocation.recorded_at),
        )
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            TrackingSession.is_active.is_(True),
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
    )

    if current_user.role == "team_lead":
        query = query.join(
            Team,
            Team.id == EmployeeProfile.team_id,
        ).filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active.is_(True),
        )

    # A session can remain marked active if a device loses connectivity during
    # checkout. Only expose live points for employees with an active attendance
    # record for the current IST workday.
    work_date = datetime.now(ZoneInfo("Asia/Kolkata")).date()
    query = query.join(
        Attendance,
        Attendance.employee_id == EmployeeProfile.id,
    ).filter(
        Attendance.attendance_date == work_date,
        Attendance.check_in.isnot(None),
        Attendance.check_out.is_(None),
    )

    results = query.all()

    return [
        LiveTrackingResponse(
            employee_id=row.employee_id,
            employee_name=row.employee_name,
            session_id=row.session_id,
            latitude=row.latitude,
            longitude=row.longitude,
            accuracy=row.accuracy,
            speed=row.speed,
            recorded_at=row.recorded_at,
        )
        for row in results
    ]


@router.get(
    "/history/{employee_id}",
    response_model=list[TrackingHistoryResponse],
)
def get_tracking_history(
    employee_id: int,
    limit: int = Query(default=500, ge=1, le=5000),
    db: Session = Depends(get_db),
    current_user: User = Depends(
        require_roles("employee", "team_lead", "admin")
    ),
):
    employee = get_visible_employee(
        db,
        current_user,
        employee_id,
    )

    sessions = (
        db.query(TrackingSession)
        .filter(TrackingSession.employee_id == employee.id)
        .order_by(TrackingSession.started_at.desc(), TrackingSession.id.desc())
        .all()
    )

    user = db.query(User).filter(User.id == employee.user_id).first()
    if user is None:
        raise HTTPException(status_code=404, detail="Employee user record not found")

    history = []
    remaining = limit

    # Apply the requested limit across the entire employee history, not once
    # per session. Select newest sessions first, then return each session's
    # selected points in chronological order for map playback.
    for session in sessions:
        if remaining <= 0:
            break

        locations = (
            db.query(GPSLocation)
            .filter(GPSLocation.session_id == session.id)
            .order_by(GPSLocation.recorded_at.desc(), GPSLocation.id.desc())
            .limit(remaining)
            .all()
        )
        locations.reverse()
        remaining -= len(locations)

        if locations:
            history.append(
                TrackingHistoryResponse(
                    employee_id=employee.id,
                    employee_name=user.full_name,
                    session_id=session.id,
                    locations=locations,
                )
            )

    return history