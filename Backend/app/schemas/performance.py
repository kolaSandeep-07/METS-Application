
from decimal import Decimal
from typing import Optional

from pydantic import BaseModel


class EmployeePerformanceItem(BaseModel):
    target_id: int
    target_name: str
    metric: str
    target_value: Decimal
    achieved_value: Optional[Decimal]
    remaining_value: Optional[Decimal]
    achievement_percentage: Optional[float]
    calculation_available: bool
    message: str


class EmployeePerformanceResponse(BaseModel):
    employee_id: int
    employee_user_id: int
    employee_name: str
    total_targets: int
    performance: list[EmployeePerformanceItem]


class TeamMemberPerformance(BaseModel):
    employee_id: int
    employee_user_id: int
    employee_code: str
    employee_name: str
    total_targets: int
    performance: list[EmployeePerformanceItem]


class TeamPerformanceResponse(BaseModel):
    team_id: int
    team_name: str
    team_lead_user_id: int
    total_employees: int
    members: list[TeamMemberPerformance]
