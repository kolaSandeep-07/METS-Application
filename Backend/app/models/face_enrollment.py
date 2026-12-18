"""Metadata for employee face enrollment.

Only encrypted provider-generated templates belong here. Raw selfies must not
be persisted by this model or logged by the API.
"""
from sqlalchemy import Column, Integer, String, Boolean, DateTime, ForeignKey, LargeBinary, func
from app.database import Base


class FaceEnrollment(Base):
    __tablename__ = "face_enrollments"

    id = Column(Integer, primary_key=True, index=True)
    employee_user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True, index=True)
    template_ciphertext = Column(LargeBinary, nullable=True)
    template_version = Column(String(50), nullable=True)
    consent_at = Column(DateTime(timezone=True), nullable=True)
    enrolled_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    is_active = Column(Boolean, nullable=False, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)
    updated_at = Column(DateTime(timezone=True), onupdate=func.now(), nullable=True)
