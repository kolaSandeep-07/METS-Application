from sqlalchemy import (
    Column, Integer, String, Text, DateTime, ForeignKey, CheckConstraint, func
)
from app.database import Base


class AttendanceCorrectionRequest(Base):
    __tablename__ = "attendance_correction_requests"
    __table_args__ = (
        CheckConstraint(
            "proposed_check_in IS NOT NULL OR proposed_check_out IS NOT NULL",
            name="ck_attendance_correction_has_change",
        ),
        CheckConstraint(
            "status IN ('pending', 'approved', 'rejected')",
            name="ck_attendance_correction_status",
        ),
    )

    id = Column(Integer, primary_key=True, index=True)
    attendance_id = Column(
        Integer, ForeignKey("attendance.id", ondelete="CASCADE"),
        nullable=False, index=True,
    )
    requested_by = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    proposed_check_in = Column(DateTime(timezone=True), nullable=True)
    proposed_check_out = Column(DateTime(timezone=True), nullable=True)
    reason = Column(Text, nullable=False)
    status = Column(String(20), nullable=False, default="pending", index=True)
    reviewed_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    reviewed_at = Column(DateTime(timezone=True), nullable=True)
    review_reason = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)
