
from typing import Optional

from pydantic import BaseModel, ConfigDict


class TeamCreate(BaseModel):
    team_name: str
    team_lead_user_id: int
    territory: Optional[str] = None


class TeamResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    team_name: str
    team_lead_user_id: Optional[int] = None
    territory: Optional[str] = None
    is_active: bool
