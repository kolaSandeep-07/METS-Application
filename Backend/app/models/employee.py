
from sqlalchemy import (
    Column,
    Integer,
    String,
    Boolean,
    Date,
    Time,
    DateTime,
    ForeignKey,
    func
)

from app.database import Base


class EmployeeProfile(Base):

    __tablename__ = "employee_profiles"

    id = Column(
        Integer,
        primary_key=True,
        index=True
    )

    # Link employee to a team
    team_id = Column(
        Integer,
        ForeignKey("teams.id"),
        nullable=True,
        index=True,
    )


    # Link this profile to the common users table
    user_id = Column(
        Integer,
        ForeignKey("users.id", ondelete="CASCADE"),
        unique=True,
        nullable=False
    )

    # Employee's official company ID
    employee_code = Column(
        String(30),
        unique=True,
        nullable=False,
        index=True
    )

    team_id = Column(
    Integer,
    ForeignKey("teams.id"),
    nullable=True,
    index=True,
)

    mobile = Column(
        String(20),
        unique=True,
        nullable=True
    )

    date_of_joining = Column(
        Date,
        nullable=True
    )

    territory = Column(
        String(100),
        nullable=True
    )

    shift_start = Column(
        Time,
        nullable=True
    )

    shift_end = Column(
        Time,
        nullable=True
    )

    is_active = Column(
        Boolean,
        default=True,
        nullable=False
    )

    created_at = Column(
        DateTime(timezone=True),
        server_default=func.now()
    )
