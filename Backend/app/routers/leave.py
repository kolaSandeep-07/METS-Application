
from datetime import date, datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from sqlalchemy import func

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.employee import EmployeeProfile
from app.models.leave import LeaveRequest
from app.models.team import Team

from app.schemas.leave import (
    LeaveCreate,
    LeaveResponse,
    LeaveReviewRequest,
    LeaveSummaryResponse,
)


router = APIRouter(
    prefix="/leaves",
    tags=["Leave Management"]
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
            detail="Active employee profile not found"
        )

    return employee


@router.post("/apply", response_model=LeaveResponse)
def apply_leave(
    request: LeaveCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee"))
):
    employee = get_employee_profile(db, current_user.id)

    # Prevent overlapping pending or approved leave requests
    overlapping_leave = (
        db.query(LeaveRequest)
        .filter(
            LeaveRequest.employee_id == employee.id,
            LeaveRequest.status.in_(["pending", "approved"]),
            LeaveRequest.start_date <= request.end_date,
            LeaveRequest.end_date >= request.start_date
        )
        .first()
    )

    if overlapping_leave:
        raise HTTPException(
            status_code=409,
            detail="You already have a pending or approved leave request for these dates"
        )

    leave = LeaveRequest(
        employee_id=employee.id,
        leave_type=request.leave_type,
        start_date=request.start_date,
        end_date=request.end_date,
        reason=request.reason,
        status="pending"
    )

    db.add(leave)
    db.commit()
    db.refresh(leave)

    return leave


@router.get(
    "/my-requests",
    response_model=list[LeaveResponse]
)
def get_my_leave_requests(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee"))
):
    employee = get_employee_profile(db, current_user.id)

    leave_requests = (
        db.query(LeaveRequest)
        .filter(
            LeaveRequest.employee_id == employee.id
        )
        .order_by(LeaveRequest.created_at.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )

    return leave_requests
@router.get(
    "/team-requests",
    response_model=list[LeaveResponse]
)
def get_team_leave_requests(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead"))
):
    team = (
        db.query(Team)
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active.is_(True),
        )
        .first()
    )

    if not team:
        raise HTTPException(
            status_code=404,
            detail="Team not found for this Team Lead"
        )

    requests = (
        db.query(LeaveRequest)
        .join(
            EmployeeProfile,
            LeaveRequest.employee_id == EmployeeProfile.id
        )
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            EmployeeProfile.team_id == team.id,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .order_by(LeaveRequest.created_at.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )

    return requests
@router.patch("/{leave_id}/review", response_model=LeaveResponse)
def review_leave_request(
    leave_id: int,
    request: LeaveReviewRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("team_lead"))
):
    team = (
        db.query(Team)
        .filter(
            Team.team_lead_user_id == current_user.id,
            Team.is_active.is_(True),
        )
        .first()
    )

    if not team:
        raise HTTPException(
            status_code=404,
            detail="Team not found"
        )

    leave = (
        db.query(LeaveRequest)
        .join(
            EmployeeProfile,
            LeaveRequest.employee_id == EmployeeProfile.id
        )
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(
            LeaveRequest.id == leave_id,
            EmployeeProfile.team_id == team.id,
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
        )
        .first()
    )

    if not leave:
        raise HTTPException(
            status_code=404,
            detail="Leave request not found in your team"
        )

    if leave.status != "pending":
        raise HTTPException(
            status_code=409,
            detail="This leave request has already been reviewed"
        )

    review_reason = request.reason.strip() if request.reason else None
    if request.decision == "rejected" and not review_reason:
        raise HTTPException(
            status_code=400,
            detail="A non-empty reason is required when rejecting leave"
        )

    leave.status = request.decision
    leave.reviewed_by = current_user.id
    leave.reviewed_at = datetime.now(timezone.utc)
    leave.review_reason = review_reason

    db.commit()
    db.refresh(leave)

    return leave

@router.get(
    "/admin/all",
    response_model=list[LeaveResponse]
)
def get_all_leave_requests(
    status: Optional[str] = Query(
        None,
        description="Filter: pending, approved, rejected"
    ),
    employee_id: Optional[int] = None,
    start_date: Optional[date] = None,
    end_date: Optional[date] = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin"))
):
    query = db.query(LeaveRequest)

    if status:
        if status not in ["pending", "approved", "rejected", "cancelled"]:
            raise HTTPException(
                status_code=400,
                detail="Invalid leave status"
            )
        query = query.filter(LeaveRequest.status == status)

    if employee_id:
        query = query.filter(
            LeaveRequest.employee_id == employee_id
        )

    if start_date:
        query = query.filter(
            LeaveRequest.start_date >= start_date
        )

    if end_date:
        query = query.filter(
            LeaveRequest.end_date <= end_date
        )

    return query.order_by(
        LeaveRequest.created_at.desc()
    ).offset(skip).limit(limit).all()

@router.get(
    "/admin/summary",
    response_model=LeaveSummaryResponse
)
def get_leave_summary(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("admin"))
):
    total = db.query(func.count(LeaveRequest.id)).scalar() or 0

    pending = (
        db.query(func.count(LeaveRequest.id))
        .filter(LeaveRequest.status == "pending")
        .scalar() or 0
    )

    approved = (
        db.query(func.count(LeaveRequest.id))
        .filter(LeaveRequest.status == "approved")
        .scalar() or 0
    )

    rejected = (
        db.query(func.count(LeaveRequest.id))
        .filter(LeaveRequest.status == "rejected")
        .scalar() or 0
    )

    cancelled = (
        db.query(func.count(LeaveRequest.id))
        .filter(LeaveRequest.status == "cancelled")
        .scalar() or 0
    )

    return {
        "total_requests": total,
        "pending_requests": pending,
        "approved_requests": approved,
        "rejected_requests": rejected,
        "cancelled_requests": cancelled
    }

@router.patch("/{leave_id}/cancel", response_model=LeaveResponse)
def cancel_my_leave_request(
    leave_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles("employee")),
):
    """Allow employees to cancel only their own pending leave request."""
    employee = get_employee_profile(db, current_user.id)
    leave = (
        db.query(LeaveRequest)
        .filter(
            LeaveRequest.id == leave_id,
            LeaveRequest.employee_id == employee.id,
        )
        .first()
    )
    if not leave:
        raise HTTPException(status_code=404, detail="Leave request not found.")
    if leave.status != "pending":
        raise HTTPException(
            status_code=409,
            detail="Only pending leave requests can be cancelled.",
        )
    leave.status = "cancelled"
    db.commit()
    db.refresh(leave)
    return leave
