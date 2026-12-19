"""METS face verification API contract.

Recognition and liveness are deliberately fail-closed until a real provider is
configured. These endpoints never accept a client-side "matched" flag and never
create or modify attendance without server-side verification.
"""
from datetime import datetime
from zoneinfo import ZoneInfo
from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from sqlalchemy.orm import Session

from app.core.dependencies import get_current_user, get_db, require_roles
from app.models.attendance import Attendance
from app.models.employee import EmployeeProfile
from app.models.user import User
from app.models.face_enrollment import FaceEnrollment

router = APIRouter(prefix="/face", tags=["Face Verification"])
MAX_IMAGE_BYTES = 5 * 1024 * 1024
ALLOWED_IMAGE_TYPES = {"image/jpeg", "image/png", "image/webp"}


async def _read_image(image: UploadFile) -> bytes:
    if image.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail="Upload a JPEG, PNG, or WEBP image.",
        )
    data = await image.read(MAX_IMAGE_BYTES + 1)
    if not data:
        raise HTTPException(status_code=400, detail="Uploaded image is empty.")
    if len(data) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Each image must be 5 MB or smaller.")
    signatures = {
        "image/jpeg": (data.startswith(b"\xff\xd8\xff"),),
        "image/png": (data.startswith(b"\x89PNG\r\n\x1a\n"),),
        "image/webp": (len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP",),
    }
    if not signatures[image.content_type][0]:
        raise HTTPException(status_code=415, detail="Image content does not match the declared file type.")
    return data


def _provider_unavailable():
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail=(
            "Face recognition and liveness provider is not configured. "
            "No biometric verification was performed; no attendance was changed."
        ),
    )


def _employee_for_user(db: Session, user_id: int) -> EmployeeProfile:
    employee = (
        db.query(EmployeeProfile)
        .filter(
            EmployeeProfile.user_id == user_id,
            EmployeeProfile.is_active.is_(True),
        )
        .first()
    )
    if not employee:
        raise HTTPException(status_code=404, detail="Active employee profile not found.")
    return employee


@router.get("/status")
def face_verification_status():
    return {
        "enabled": False,
        "provider_configured": False,
        "recognition": "not_configured",
        "liveness": "not_configured",
        "message": "Face verification is disabled until a recognition and liveness provider is configured.",
    }


@router.post("/enrollment/initiate")
def initiate_face_enrollment(
    current_user: User = Depends(require_roles("admin")),
):
    """Admin-only enrollment initiation contract; no biometric data is stored."""
    return {
        "status": "provider_required",
        "employee_user_id_required": True,
        "consent_required": True,
        "message": "Configure a biometric provider before enrollment can begin.",
    }


@router.post("/enrollment/complete")
async def complete_face_enrollment(
    employee_user_id: int,
    consent: bool,
    reference_image: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    if not consent:
        raise HTTPException(status_code=400, detail="Explicit employee consent is required.")
    _employee_for_user(db, employee_user_id)
    await _read_image(reference_image)
    _provider_unavailable()


@router.post("/challenges")
def create_face_challenge(
    current_user: User = Depends(get_current_user),
):
    """Challenge issuance is disabled until challenge-bound liveness is available."""
    _provider_unavailable()


@router.post("/demo/capture")
async def demo_face_capture(
    selfie_image: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    """Accept a consented demo camera capture without claiming biometric verification.

    The image is validated in memory and discarded. This endpoint deliberately
    performs no face matching, liveness detection, persistence, or attendance write.
    """
    _employee_for_user(db, current_user.id)
    image_bytes = await _read_image(selfie_image)
    # Keep the capture transient; never persist or log demo biometric imagery.
    del image_bytes
    return {
        "status": "demo_capture_accepted",
        "mode": "simulated",
        "biometric_match_performed": False,
        "liveness_performed": False,
        "image_persisted": False,
        "attendance_recorded": False,
        "message": (
            "Demo camera capture received. Face matching and liveness are simulated "
            "and are not being performed; no attendance was recorded."
        ),
    }


@router.post("/verify")
async def verify_face(
    reference_image: UploadFile = File(...),
    selfie_image: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
):
    await _read_image(reference_image)
    await _read_image(selfie_image)
    _provider_unavailable()


@router.post("/attendance/check-in")
async def face_check_in(
    latitude: float,
    longitude: float,
    challenge_id: str,
    selfie_image: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    _employee_for_user(db, current_user.id)
    await _read_image(selfie_image)
    # Do not call the existing check-in route or write an Attendance row until
    # a server-side face match AND liveness result have both passed.
    _provider_unavailable()


@router.post("/attendance/check-out")
async def face_check_out(
    latitude: float,
    longitude: float,
    challenge_id: str,
    selfie_image: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    _employee_for_user(db, current_user.id)
    await _read_image(selfie_image)
    # Existing attendance remains untouched unless provider verification passes.
    _provider_unavailable()


@router.get("/attendance/active")
def get_active_face_attendance(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    employee = _employee_for_user(db, current_user.id)
    today = datetime.now(ZoneInfo("Asia/Kolkata")).date()
    record = (
        db.query(Attendance)
        .filter(
            Attendance.employee_id == employee.id,
            Attendance.attendance_date == today,
        )
        .first()
    )
    if not record:
        return {"active": False, "attendance": None}
    return {
        "active": bool(record.check_in and not record.check_out),
        "attendance": {
            "id": record.id,
            "attendance_date": record.attendance_date,
            "check_in": record.check_in,
            "check_out": record.check_out,
        },
    }



@router.get("/enrollments")
def list_face_enrollments(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    """List enrollment metadata only; never expose biometric templates."""
    rows = (
        db.query(FaceEnrollment)
        .order_by(FaceEnrollment.created_at.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )
    return [
        {
            "id": row.id,
            "employee_user_id": row.employee_user_id,
            "template_version": row.template_version,
            "consent_at": row.consent_at,
            "enrolled_by": row.enrolled_by,
            "is_active": row.is_active,
            "created_at": row.created_at,
        }
        for row in rows
    ]


@router.get("/enrollments/{employee_user_id}")
def get_face_enrollment(
    employee_user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    """Return one employee enrollment record without exposing its template."""
    row = (
        db.query(FaceEnrollment)
        .filter(FaceEnrollment.employee_user_id == employee_user_id)
        .first()
    )
    if not row:
        raise HTTPException(status_code=404, detail="Face enrollment not found.")
    return {
        "id": row.id,
        "employee_user_id": row.employee_user_id,
        "template_version": row.template_version,
        "consent_at": row.consent_at,
        "enrolled_by": row.enrolled_by,
        "is_active": row.is_active,
        "has_encrypted_template": bool(row.template_ciphertext),
        "created_at": row.created_at,
        "updated_at": row.updated_at,
    }

@router.post("/enrollments/{employee_user_id}/revoke")
def revoke_face_enrollment(
    employee_user_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin")),
):
    """Revoke enrollment and erase the stored encrypted template."""
    row = (
        db.query(FaceEnrollment)
        .filter(FaceEnrollment.employee_user_id == employee_user_id)
        .first()
    )
    if not row:
        raise HTTPException(status_code=404, detail="Face enrollment not found.")
    row.is_active = False
    row.template_ciphertext = None
    row.consent_at = None
    db.commit()
    return {
        "status": "revoked",
        "employee_user_id": employee_user_id,
        "message": "Enrollment revoked and stored template erased.",
    }
