
from sqlalchemy import (
    Column,
    Integer,
    String,
    Boolean,
    DateTime,
    ForeignKey,
    func
)

from app.database import Base


class TeamLeadProfile(Base):

    __tablename__ = "team_lead_profiles"

    id = Column(
        Integer,
        primary_key=True,
        index=True
    )

    # Connect Team Lead profile to the common login account
    user_id = Column(
        Integer,
        ForeignKey("users.id", ondelete="CASCADE"),
        unique=True,
        nullable=False
    )

    # Official Team Lead identification code
    team_lead_code = Column(
        String(30),
        unique=True,
        nullable=False,
        index=True
    )

    mobile = Column(
        String(20),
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
