from datetime import date, datetime
from typing import Optional

from pydantic import BaseModel


class VisitHistoryItem(BaseModel):
    id: int
    employee_user_id: int
    employee_name: Optional[str]
    customer_id: Optional[int]
    customer_name: Optional[str]
    retailer_id: Optional[int]
    retailer_name: Optional[str]
    visit_date: date
    purpose: str
    status: str
    submitted_at: Optional[datetime]
    reviewed_at: Optional[datetime]
    rejection_reason: Optional[str]
    evidence_count: int


class VisitHistoryList(BaseModel):
    total: int
    skip: int
    limit: int
    items: list[VisitHistoryItem]