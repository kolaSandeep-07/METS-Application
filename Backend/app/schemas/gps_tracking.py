from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field, ConfigDict


class GPSLocationRequest(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    accuracy: Optional[float] = Field(default=None, ge=0)
    speed: Optional[float] = Field(default=None, ge=0)
    recorded_at: Optional[datetime] = None


class GPSLocationResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    session_id: int
    latitude: float
    longitude: float
    accuracy: Optional[float] = None
    speed: Optional[float] = None
    recorded_at: datetime


class TrackingSessionResponse(BaseModel):
    id: int
    employee_id: int
    started_at: datetime
    stopped_at: Optional[datetime] = None
    is_active: bool

    model_config = ConfigDict(from_attributes=True)


class LiveTrackingResponse(BaseModel):
    employee_id: int
    employee_name: str
    session_id: int
    latitude: float
    longitude: float
    accuracy: Optional[float] = None
    speed: Optional[float] = None
    recorded_at: datetime


class TrackingHistoryResponse(BaseModel):
    employee_id: int
    employee_name: str
    session_id: int
    locations: list[GPSLocationResponse]