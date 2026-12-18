
from sqlalchemy import (
    Column,
    Integer,
    String,
    Date,
    DateTime,
    ForeignKey,
    Numeric,
    Boolean,
    CheckConstraint,
    func,
)

from app.database import Base


class Target(Base):
    __tablename__ = "targets"

    __table_args__ = (
        CheckConstraint(
            "target_value > 0",
            name="ck_target_value_positive"
        ),
        CheckConstraint(
            "start_date <= end_date",
            name="ck_target_dates_valid"
        ),
        CheckConstraint(
            """
            (assignment_type = 'employee'
             AND employee_id IS NOT NULL
             AND team_id IS NULL)
            OR
            (assignment_type = 'team'
             AND team_id IS NOT NULL
             AND employee_id IS NULL)
            """,
            name="ck_target_assignment_valid"
        ),
    )

    id = Column(Integer, primary_key=True, index=True)

    name = Column(String(150), nullable=False)

    metric = Column(String(50), nullable=False)

    target_value = Column(Numeric(14, 2), nullable=False)

    assignment_type = Column(String(20), nullable=False)

    employee_id = Column(
        Integer,
        ForeignKey("employee_profiles.id"),
        nullable=True,
        index=True
    )

    team_id = Column(
        Integer,
        ForeignKey("teams.id"),
        nullable=True,
        index=True
    )

    period = Column(String(20), nullable=False)

    start_date = Column(Date, nullable=False)

    end_date = Column(Date, nullable=False)

    is_active = Column(Boolean, default=True, nullable=False)

    created_by = Column(
        Integer,
        ForeignKey("users.id"),
        nullable=False
    )

    created_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False
    )

    updated_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False
    )
