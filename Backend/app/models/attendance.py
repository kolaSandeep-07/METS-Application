
from sqlalchemy import (
    Column,
    Integer,
    String,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Boolean,
    UniqueConstraint,
    func
)

from app.database import Base


class Attendance(Base):

    __tablename__ = "attendance"

    __table_args__ = (
        UniqueConstraint(
            "employee_id",
            "attendance_date",
            name="unique_employee_attendance_date"
        ),
    )

    id = Column(
        Integer,
        primary_key=True,
        index=True
    )

    employee_id = Column(
        Integer,
        ForeignKey("employee_profiles.id", ondelete="CASCADE"),
        nullable=False,
        index=True
    )

    attendance_date = Column(
        Date,
        nullable=False,
        index=True
    )

    check_in = Column(
        DateTime(timezone=True),
        nullable=True
    )

    check_out = Column(
        DateTime(timezone=True),
        nullable=True
    )

    check_in_latitude = Column(
        Float,
        nullable=True
    )

    check_in_longitude = Column(
        Float,
        nullable=True
    )

    check_out_latitude = Column(
        Float,
        nullable=True
    )

    check_out_longitude = Column(
        Float,
        nullable=True
    )

    check_in_photo_url = Column(
        String(500),
        nullable=True
    )

    check_out_photo_url = Column(
        String(500),
        nullable=True
    )

    is_approved = Column(
        Boolean,
        default=False,
        nullable=False
    )

    created_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False
    )
