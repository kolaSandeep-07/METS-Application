from pathlib import Path
from uuid import uuid4

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.evidence import VisitEvidence
from app.models.user import User
from app.routers.visits import find_visit, EDITABLE
from app.schemas.evidence import EvidenceResponse

router = APIRouter(prefix="/visits/{visit_id}/evidence", tags=["Visit Evidence"])

employee_only = require_roles("employee")
any_role = require_roles("employee", "team_lead", "admin")

UPLOAD_ROOT = Path(__file__).resolve().parents[2] / "uploads" / "visits"
MAX_SIZE = 5 * 1024 * 1024


def detect_type(content: bytes):
    if content.startswith(b"\xff\xd8\xff"):
        return "image/jpeg", ".jpg"
    if content.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png", ".png"
    raise HTTPException(status_code=415, detail="Only JPG and PNG images are allowed")


@router.post("", response_model=EvidenceResponse, status_code=201)
def upload_evidence(
    visit_id: int,
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    user: User = Depends(employee_only)
):
    visit = find_visit(visit_id, db, user)
    if visit.status not in EDITABLE:
        raise HTTPException(status_code=409, detail=f"Cannot add evidence to a {visit.status} visit")

    content = file.file.read(MAX_SIZE + 1)
    if len(content) > MAX_SIZE:
        raise HTTPException(status_code=413, detail="File is larger than 5 MB")
    content_type, extension = detect_type(content)

    folder = UPLOAD_ROOT / str(visit.id)
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{uuid4().hex}{extension}"
    path.write_bytes(content)

    evidence = VisitEvidence(
        visit_id=visit.id,
        file_name=path.name,
        content_type=content_type,
        file_size=len(content),
        uploaded_by=user.id
    )
    try:
        db.add(evidence)
        db.commit()
    except Exception:
        db.rollback()
        path.unlink(missing_ok=True)
        raise
    db.refresh(evidence)
    return evidence


@router.get("", response_model=list[EvidenceResponse])
def list_evidence(
    visit_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(any_role)
):
    find_visit(visit_id, db, user)
    return (
        db.query(VisitEvidence)
        .filter(VisitEvidence.visit_id == visit_id)
        .order_by(VisitEvidence.id)
        .all()
    )


@router.get("/{evidence_id}/file")
def get_evidence_file(
    visit_id: int,
    evidence_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(any_role)
):
    find_visit(visit_id, db, user)
    evidence = db.query(VisitEvidence).filter(
        VisitEvidence.id == evidence_id,
        VisitEvidence.visit_id == visit_id
    ).first()
    if not evidence:
        raise HTTPException(status_code=404, detail="Evidence not found")
    visit_folder = (UPLOAD_ROOT / str(visit_id)).resolve()
    path = (visit_folder / evidence.file_name).resolve()
    # Treat database file names as untrusted input too: never allow a stored
    # path to escape this visit's private evidence directory.
    if path.parent != visit_folder or not path.is_file():
        raise HTTPException(status_code=404, detail="File is missing")
    return FileResponse(
        path,
        media_type=evidence.content_type,
        headers={
            "Cache-Control": "private, no-store",
            "X-Content-Type-Options": "nosniff",
            "Content-Disposition": "inline",
        },
    )