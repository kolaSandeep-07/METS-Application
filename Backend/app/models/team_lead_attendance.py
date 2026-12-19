from sqlalchemy import (
    Boolean,
    Column,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    func,
)

from app.database import Base


class TeamLeadAttendance(Base):
    """Personal attendance for Team Leads, separate from employee attendance."""

    __tablename__ = "team_lead_attendance"
    __table_args__ = (
        UniqueConstraint(
            "team_lead_id",
            "attendance_date",
            name="uq_team_lead_attendance_date",
        ),
    )

    id = Column(Integer, primary_key=True, index=True)
    team_lead_id = Column(
        Integer,
        ForeignKey("team_lead_profiles.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    attendance_date = Column(Date, nullable=False, index=True)
    check_in = Column(DateTime(timezone=True), nullable=True)
    check_out = Column(DateTime(timezone=True), nullable=True)
    check_in_latitude = Column(Float, nullable=True)
    check_in_longitude = Column(Float, nullable=True)
    check_out_latitude = Column(Float, nullable=True)
    check_out_longitude = Column(Float, nullable=True)
    check_in_photo_url = Column(String(500), nullable=True)
    check_out_photo_url = Column(String(500), nullable=True)
    face_verified_at_check_in = Column(Boolean, nullable=False, default=False)
    face_verified_at_check_out = Column(Boolean, nullable=False, default=False)
    liveness_verified_at_check_in = Column(Boolean, nullable=False, default=False)
    liveness_verified_at_check_out = Column(Boolean, nullable=False, default=False)
    approval_status = Column(String(20), nullable=False, default="pending")
    review_reason = Column(Text, nullable=True)
    reviewed_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    reviewed_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)
