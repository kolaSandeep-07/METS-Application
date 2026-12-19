from sqlalchemy import Column, Integer, String, Text, DateTime, ForeignKey, func

from app.database import Base


class VisitApprovalHistory(Base):
    __tablename__ = "visit_approval_history"

    id = Column(Integer, primary_key=True, index=True)
    visit_id = Column(Integer, ForeignKey("field_visits.id"), nullable=False, index=True)
    action = Column(String(20), nullable=False)
    from_status = Column(String(20), nullable=True)
    to_status = Column(String(20), nullable=True)
    actor_user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    reason = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())