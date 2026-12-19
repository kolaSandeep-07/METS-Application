from datetime import date
from typing import Optional

from pydantic import BaseModel


class DateRange(BaseModel):
    period: str
    start_date: date
    end_date: date


class DashboardSummary(BaseModel):
    date_range: DateRange
    total_employees: int
    total_teams: int
    approved_visits: int


class EmployeePerformanceItem(BaseModel):
    employee_id: int
    user_id: int
    employee_code: str
    full_name: str
    team_id: Optional[int]
    team_name: Optional[str]
    is_active: bool
    total_visits: int
    approved_visits: int
    pending_visits: int
    rejected_visits: int
    correction_requested_visits: int


class EmployeePerformanceReport(BaseModel):
    date_range: DateRange
    total: int
    skip: int
    limit: int
    items: list[EmployeePerformanceItem]


class TeamPerformanceItem(BaseModel):
    team_id: int
    team_name: str
    team_lead_user_id: Optional[int]
    employee_count: int
    total_visits: int
    total_approved_visits: int
    employees: list[EmployeePerformanceItem]


class TeamPerformanceReport(BaseModel):
    date_range: DateRange
    total: int
    skip: int
    limit: int
    items: list[TeamPerformanceItem]