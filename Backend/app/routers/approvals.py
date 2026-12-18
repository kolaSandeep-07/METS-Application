
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.approval import VisitApprovalHistory
from app.models.user import User
from app.models.visit import FieldVisit
from app.routers.visits import find_visit, visible_visits
from app.schemas.approval import HistoryResponse, RejectRequest
from app.schemas.visit import VisitList, VisitResponse
from app.services.notification_service import add_notification

router = APIRouter(prefix="/approvals", tags=["Visit Approvals"])

team_lead_only = require_roles("team_lead")
any_role = require_roles("employee", "team_lead", "admin")


def review_visit(
    visit_id: int,
    db: Session,
    user: User,
    new_status: str,
    reason=None
):
    visit = find_visit(visit_id, db, user)

    if visit.status != "submitted":
        raise HTTPException(
            status_code=409,
            detail=f"Only submitted visits can be reviewed (this one is {visit.status})"
        )

    previous_status = visit.status

    visit.status = new_status
    visit.reviewed_by = user.id
    visit.reviewed_at = datetime.now(timezone.utc)
    visit.rejection_reason = reason

    # Record approval history
    db.add(
        VisitApprovalHistory(
            visit_id=visit.id,
            action=new_status,
            from_status=previous_status,
            to_status=new_status,
            actor_user_id=user.id,
            reason=reason
        )
    )

    # Prepare employee notification
    if new_status == "approved":
        title = "Visit Approved"
        message = f"Your visit #{visit.id} has been approved."
        notification_type = "visit_approved"

    elif new_status == "correction_requested":
        title = "Correction Requested"
        message = (
            f"Please update visit #{visit.id} and resubmit it. "
            f"Team Lead note: {reason}"
        )
        notification_type = "visit_correction_requested"

    else:
        title = "Visit Rejected"
        message = (
            f"Your visit #{visit.id} has been rejected. "
            f"Reason: {reason}"
        )
        notification_type = "visit_rejected"

    add_notification(
        db=db,
        user_id=visit.employee_user_id,
        title=title,
        message=message,
        notification_type=notification_type,
        related_entity_type="visit",
        related_entity_id=visit.id,
    )

    db.commit()
    db.refresh(visit)

    return visit


@router.get("/pending", response_model=VisitList)
def pending_approvals(
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User = Depends(team_lead_only)
):
    query = visible_visits(db, user).filter(
        FieldVisit.status == "submitted"
    )

    total = query.count()

    items = (
        query.order_by(FieldVisit.submitted_at)
        .offset(skip)
        .limit(limit)
        .all()
    )

    return {"total": total, "items": items}


@router.post("/{visit_id}/approve", response_model=VisitResponse)
def approve_visit(
    visit_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(team_lead_only)
):
    return review_visit(
        visit_id, db, user, "approved"
    )


@router.post("/{visit_id}/reject", response_model=VisitResponse)
def reject_visit(
    visit_id: int,
    data: RejectRequest,
    db: Session = Depends(get_db),
    user: User = Depends(team_lead_only)
):
    return review_visit(
        visit_id, db, user, "rejected", data.reason
    )


@router.post("/{visit_id}/request-correction", response_model=VisitResponse)
def request_visit_correction(
    visit_id: int,
    data: RejectRequest,
    db: Session = Depends(get_db),
    user: User = Depends(team_lead_only)
):
    reason = data.reason.strip()

    if not reason:
        raise HTTPException(
            status_code=400,
            detail="A reason is required when requesting a correction"
        )

    return review_visit(
        visit_id, db, user, "correction_requested", reason
    )


@router.get("/{visit_id}/history", response_model=list[HistoryResponse])
def approval_history(
    visit_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(any_role)
):
    find_visit(visit_id, db, user)

    return (
        db.query(VisitApprovalHistory)
        .filter(VisitApprovalHistory.visit_id == visit_id)
        .order_by(VisitApprovalHistory.id)
        .all()
    )
