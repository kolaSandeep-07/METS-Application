from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field


class RejectRequest(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    reason: str = Field(min_length=5, max_length=500)


class HistoryResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    visit_id: int
    action: str
    from_status: Optional[str]
    to_status: Optional[str]
    actor_user_id: int
    reason: Optional[str]
    created_at: datetime