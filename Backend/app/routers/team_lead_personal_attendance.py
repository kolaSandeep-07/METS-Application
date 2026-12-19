"""Personal attendance endpoints for Team Leads.

The attendance write endpoints intentionally fail closed until a real server-side
face recognition and liveness provider is configured. No client-side match flag
or demo selfie can create an attendance record.
"""
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.core.face_verification import get_face_provider
from app.models.team_lead import TeamLeadProfile
from app.models.team_lead_attendance import TeamLeadAttendance
from app.models.user import User
from app.schemas.team_lead_attendance import TeamLeadAttendanceResponse

router = APIRouter(prefix="/team-leads/attendance/me", tags=["Team Lead Personal Attendance"])
MAX_SELFIE_BYTES = 5 * 1024 * 1024
ALLOWED_IMAGE_TYPES = {"image/jpeg", "image/png", "image/webp"}


def _team_lead_profile(db: Session, user_id: int) -> TeamLeadProfile:
    profile = (
        db.query(TeamLeadProfile)
        .filter(
            TeamLeadProfile.user_id == user_id,
            TeamLeadProfile.is_active.is_(True),
        )
        .first()
    )
    if profile is None:
        raise HTTPException(status_code=404, detail="Active Team Lead profile not found.")
    return profile


async def _validate_selfie(image: UploadFile) -> bytes:
    if image.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(status_code=415, detail="Upload a JPEG, PNG, or WEBP selfie.")
    data = await image.read(MAX_SELFIE_BYTES + 1)
    if not data:
        raise HTTPException(status_code=400, detail="Selfie image is empty.")
    if len(data) > MAX_SELFIE_BYTES:
        raise HTTPException(status_code=413, detail="Selfie image must be 5 MB or smaller.")
    signatures = {
        "image/jpeg": data.startswith(b"\xff\xd8\xff"),
        "image/png": data.startswith(b"\x89PNG\r\n\x1a\n"),
        "image/webp": len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP",
    }
    if not signatures[image.content_type]:
        raise HTTPException(status_code=415, detail="Image content does not match its declared type.")
    return data


def _provider_required():
    # get_face_provider() raises HTTP 503 until a vetted provider is configured.
    get_face_provider()


@router.get("", response_model=list[TeamLeadAttendanceResponse])
def my_attendance_history(
    month: str | None = Query(default=None, pattern=r"^\d{4}-(0[1-9]|1[0-2])$"),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead")),
):
    profile = _team_lead_profile(db, current_user.id)
    query = db.query(TeamLeadAttendance).filter(
        TeamLeadAttendance.team_lead_id == profile.id
    )
    if month:
        year, month_number = map(int, month.split("-"))
        start = datetime(year, month_number, 1).date()
        end = (
            datetime(year + 1, 1, 1).date()
            if month_number == 12
            else datetime(year, month_number + 1, 1).date()
        )
        query = query.filter(
            TeamLeadAttendance.attendance_date >= start,
            TeamLeadAttendance.attendance_date < end,
        )
    return query.order_by(TeamLeadAttendance.attendance_date.desc()).limit(100).all()


@router.get("/today", response_model=TeamLeadAttendanceResponse | None)
def my_today_attendance(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead")),
):
    profile = _team_lead_profile(db, current_user.id)
    today = datetime.now(ZoneInfo("Asia/Kolkata")).date()
    return (
        db.query(TeamLeadAttendance)
        .filter(
            TeamLeadAttendance.team_lead_id == profile.id,
            TeamLeadAttendance.attendance_date == today,
        )
        .first()
    )


@router.post("/check-in", response_model=TeamLeadAttendanceResponse)
async def check_in(
    latitude: float = Query(ge=-90, le=90),
    longitude: float = Query(ge=-180, le=180),
    selfie_image: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead")),
):
    profile = _team_lead_profile(db, current_user.id)
    await _validate_selfie(selfie_image)
    _provider_required()
    # Deliberately unreachable until the provider contract is implemented.
    raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="Face verification provider is not configured.")


@router.post("/check-out", response_model=TeamLeadAttendanceResponse)
async def check_out(
    latitude: float = Query(ge=-90, le=90),
    longitude: float = Query(ge=-180, le=180),
    selfie_image: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead")),
):
    profile = _team_lead_profile(db, current_user.id)
    await _validate_selfie(selfie_image)
    _provider_required()
    raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="Face verification provider is not configured.")
