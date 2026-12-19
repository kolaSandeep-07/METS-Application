
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from sqlalchemy import update

from app.core.dependencies import get_db, require_roles
from app.models.user import User
from app.models.notification import Notification

from app.schemas.notification import (
    NotificationResponse,
    NotificationListResponse,
    NotificationMessageResponse,
    NotificationReadUpdate,
)

router = APIRouter(
    prefix="/notifications",
    tags=["Notifications"]
)

all_roles = require_roles("employee", "team_lead", "admin")


@router.get("", response_model=NotificationListResponse)
@router.get("/me", response_model=NotificationListResponse)
def get_my_notifications(
    unread_only: bool = False,
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles)
):
    base_query = db.query(Notification).filter(
        Notification.user_id == current_user.id
    )

    unread_count = base_query.filter(
        Notification.is_read.is_(False)
    ).count()

    query = base_query

    if unread_only:
        query = query.filter(
            Notification.is_read.is_(False)
        )

    total = query.count()

    notifications = (
        query
        .order_by(
            Notification.created_at.desc(),
            Notification.id.desc()
        )
        .offset(skip)
        .limit(limit)
        .all()
    )

    return NotificationListResponse(
        total=total,
        unread_count=unread_count,
        items=notifications
    )


@router.patch("/{notification_id}", response_model=NotificationResponse)
def update_notification_read_state(
    notification_id: int,
    data: NotificationReadUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles),
):
    """Update only the authenticated user's notification read state."""
    notification = (
        db.query(Notification)
        .filter(
            Notification.id == notification_id,
            Notification.user_id == current_user.id,
        )
        .first()
    )
    if not notification:
        raise HTTPException(status_code=404, detail="Notification not found")

    notification.is_read = data.is_read
    notification.read_at = datetime.now(timezone.utc) if data.is_read else None
    db.commit()
    db.refresh(notification)
    return notification


@router.get("/unread-count")
def get_unread_count(
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles)
):
    count = (
        db.query(Notification)
        .filter(
            Notification.user_id == current_user.id,
            Notification.is_read.is_(False)
        )
        .count()
    )

    return {"unread_count": count}


@router.patch(
    "/{notification_id}/read",
    response_model=NotificationResponse
)
def mark_notification_read(
    notification_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles)
):
    notification = (
        db.query(Notification)
        .filter(
            Notification.id == notification_id,
            Notification.user_id == current_user.id
        )
        .first()
    )

    if not notification:
        raise HTTPException(
            status_code=404,
            detail="Notification not found"
        )

    if not notification.is_read:
        notification.is_read = True
        notification.read_at = datetime.now(timezone.utc)

        db.commit()
        db.refresh(notification)

    return notification


@router.patch(
    "/read-all",
    response_model=NotificationMessageResponse
)
def mark_all_notifications_read(
    db: Session = Depends(get_db),
    current_user: User = Depends(all_roles)
):
    now = datetime.now(timezone.utc)
    result = db.execute(
        update(Notification)
        .where(
            Notification.user_id == current_user.id,
            Notification.is_read.is_(False),
        )
        .values(is_read=True, read_at=now)
        .execution_options(synchronize_session=False)
    )
    db.commit()

    return NotificationMessageResponse(
        message="All notifications marked as read",
        updated_count=result.rowcount or 0,
    )
