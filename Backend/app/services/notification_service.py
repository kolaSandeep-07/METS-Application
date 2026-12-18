
from sqlalchemy.orm import Session

from app.models.notification import Notification


def add_notification(
    db: Session,
    user_id: int,
    title: str,
    message: str,
    notification_type: str,
    related_entity_type: str = None,
    related_entity_id: int = None,
):
    notification = Notification(
        user_id=user_id,
        title=title,
        message=message,
        notification_type=notification_type,
        related_entity_type=related_entity_type,
        related_entity_id=related_entity_id,
    )

    db.add(notification)
    return notification
