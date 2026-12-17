from sqlalchemy import (
    Column, Integer, String, Text, Date, DateTime, ForeignKey, CheckConstraint, func
)

from app.database import Base


class FieldVisit(Base):
    __tablename__ = "field_visits"
    __table_args__ = (
        CheckConstraint(
            "(customer_id IS NULL) <> (retailer_id IS NULL)",
            name="ck_visit_one_party"
        ),
    )

    id = Column(Integer, primary_key=True, index=True)
    employee_user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    customer_id = Column(Integer, ForeignKey("customers.id"), nullable=True, index=True)
    retailer_id = Column(Integer, ForeignKey("retailers.id"), nullable=True, index=True)
    visit_date = Column(Date, nullable=False, index=True)
    purpose = Column(String(255), nullable=False)
    notes = Column(Text, nullable=True)
    status = Column(String(20), nullable=False, default="draft", index=True)
    submitted_at = Column(DateTime(timezone=True), nullable=True)
    reviewed_by = Column(Integer, ForeignKey("users.id"), nullable=True)
    reviewed_at = Column(DateTime(timezone=True), nullable=True)
    rejection_reason = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())