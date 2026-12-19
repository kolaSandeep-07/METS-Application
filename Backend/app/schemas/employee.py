
from datetime import date, time
from typing import Optional
from pydantic import BaseModel, ConfigDict, EmailStr, Field


class AdminEmployeeCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8)
    employee_code: str = Field(min_length=1, max_length=30)
    mobile: Optional[str] = None
    territory: Optional[str] = None
    team_id: int


class AdminEmployeeCreated(BaseModel):
    user_id: int
    full_name: str
    email: EmailStr
    role: str
    employee_profile_id: int
    employee_code: str
    team_id: int


class EmployeeProfileResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    employee_code: str
    mobile: Optional[str] = None
    date_of_joining: Optional[date] = None
    territory: Optional[str] = None
    shift_start: Optional[time] = None
    shift_end: Optional[time] = None
    is_active: bool


class TeamEmployeeResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    employee_code: str
    full_name: str
    email: str
    mobile: Optional[str] = None
    territory: Optional[str] = None
    is_active: bool

class AdminEmployeeUpdate(BaseModel):
    full_name: Optional[str] = Field(
        default=None, min_length=2, max_length=100
    )
    email: Optional[EmailStr] = None
    mobile: Optional[str] = None
    territory: Optional[str] = None
    team_id: Optional[int] = None
    date_of_joining: Optional[date] = None
    shift_start: Optional[time] = None
    shift_end: Optional[time] = None
    is_active: Optional[bool] = None



class EmployeeSelfResponse(BaseModel):
    """Combined account and employee profile for the employee home/profile screens."""
    id: int
    user_id: int
    full_name: str
    email: EmailStr
    role: str
    employee_code: str
    mobile: Optional[str] = None
    date_of_joining: Optional[date] = None
    territory: Optional[str] = None
    shift_start: Optional[time] = None
    shift_end: Optional[time] = None
    team_id: Optional[int] = None
    team_name: Optional[str] = None
    team_lead_name: Optional[str] = None
    is_active: bool
