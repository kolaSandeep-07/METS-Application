from sqlalchemy import Column, DateTime, ForeignKey, Index, Integer, String, func

from app.database import Base


class AuditLog(Base):
    """Append-only record of successful or rejected write requests."""

    __tablename__ = "audit_logs"

    id = Column(Integer, primary_key=True, index=True)
    actor_user_id = Column(Integer, ForeignKey("users.id"), nullable=True, index=True)
    action = Column(String(20), nullable=False, index=True)
    resource_type = Column(String(100), nullable=False, index=True)
    resource_id = Column(String(100), nullable=True)
    endpoint = Column(String(500), nullable=False)
    http_method = Column(String(10), nullable=False)
    status_code = Column(Integer, nullable=False, index=True)
    ip_address = Column(String(45), nullable=True)
    user_agent = Column(String(255), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False, index=True)

    __table_args__ = (
        Index("ix_audit_logs_created_actor", "created_at", "actor_user_id"),
    )
