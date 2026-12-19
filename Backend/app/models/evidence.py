from sqlalchemy import Column, Integer, String, DateTime, ForeignKey, func

from app.database import Base


class VisitEvidence(Base):
    __tablename__ = "visit_evidence"

    id = Column(Integer, primary_key=True, index=True)
    visit_id = Column(Integer, ForeignKey("field_visits.id"), nullable=False, index=True)
    file_name = Column(String(100), nullable=False, unique=True)
    content_type = Column(String(50), nullable=False)
    file_size = Column(Integer, nullable=False)
    uploaded_by = Column(Integer, ForeignKey("users.id"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())