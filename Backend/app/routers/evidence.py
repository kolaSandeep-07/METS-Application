from io import BytesIO
from uuid import uuid4

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.evidence import VisitEvidence
from app.models.user import User
from app.routers.visits import find_visit, EDITABLE
from app.schemas.evidence import EvidenceResponse
from app.services.evidence_storage import get_evidence_storage, StorageConfigurationError

router = APIRouter(prefix="/visits/{visit_id}/evidence", tags=["Visit Evidence"])

employee_only = require_roles("employee")
any_role = require_roles("employee", "team_lead", "admin")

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

    # Server-generated object keys are unique and scoped to one visit.
    object_key = f"visits/{visit.id}/{uuid4().hex}{extension}"
    storage = get_evidence_storage()
    try:
        storage.save(object_key, content, content_type)
    except StorageConfigurationError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=502, detail="Evidence storage is unavailable") from exc

    evidence = VisitEvidence(
        visit_id=visit.id,
        file_name=object_key,
        content_type=content_type,
        file_size=len(content),
        uploaded_by=user.id
    )
    try:
        db.add(evidence)
        db.commit()
    except Exception:
        db.rollback()
        try:
            storage.delete(object_key)
        except Exception:
            # Preserve the original database error; an orphan cleanup job can
            # reconcile the private object if the storage delete also failed.
            pass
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

    # Evidence keys are server-generated and scoped to the requested visit.
    # S3 objects are streamed through this authenticated route; no public
    # bucket or permanent object URL is exposed.
    expected_prefix = f"visits/{visit_id}/"
    # Existing development rows stored only the generated basename. Preserve
    # access to those files in local mode while all new rows use scoped keys.
    object_key = evidence.file_name
    if "/" not in object_key and object_key not in {"", ".", ".."}:
        object_key = f"{expected_prefix}{object_key}"
    if not object_key.startswith(expected_prefix) or ".." in object_key:
        raise HTTPException(status_code=404, detail="File is missing")
    try:
        content = get_evidence_storage().read(object_key)
    except FileNotFoundError as exc:
        raise HTTPException(status_code=404, detail="File is missing") from exc
    except StorageConfigurationError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=502, detail="Evidence storage is unavailable") from exc

    return StreamingResponse(
        BytesIO(content),
        media_type=evidence.content_type,
        headers={
            "Cache-Control": "private, no-store",
            "X-Content-Type-Options": "nosniff",
            "Content-Disposition": "inline",
        },
    )
