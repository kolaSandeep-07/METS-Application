import calendar
import csv
from io import StringIO
from collections import defaultdict
from datetime import date, datetime, timedelta
from typing import Literal, Optional
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query
from fastapi.responses import StreamingResponse
from sqlalchemy import and_, func, or_, select
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.employee import EmployeeProfile
from app.models.team import Team
from app.models.user import User
from app.models.visit import FieldVisit
from app.schemas.reports import (
    DashboardSummary,
    DateRange,
    EmployeePerformanceItem,
    EmployeePerformanceReport,
    TeamPerformanceItem,
    TeamPerformanceReport,
)

router = APIRouter(prefix="/reports", tags=["Reports & Analytics"])

admin_only = require_roles("admin")
admin_or_team_lead = require_roles("admin", "team_lead")
any_role = require_roles("employee", "team_lead", "admin")

IST = ZoneInfo("Asia/Kolkata")
MAX_CUSTOM_DAYS = 366


def get_date_range(
    period: Literal["daily", "weekly", "monthly", "custom"] = Query(
        "monthly", description="daily, weekly (Mon-Sun), monthly or custom"
    ),
    anchor_date: Optional[date] = Query(
        None, alias="date",
        description="Any date inside the period (default: today, IST). Ignored for custom."
    ),
    start_date: Optional[date] = Query(None, description="Required for custom"),
    end_date: Optional[date] = Query(None, description="Required for custom"),
) -> DateRange:
    if period == "custom":
        if start_date is None or end_date is None:
            raise HTTPException(
                status_code=400,
                detail="start_date and end_date are required for a custom range"
            )
        if start_date > end_date:
            raise HTTPException(status_code=400, detail="start_date cannot be after end_date")
        if (end_date - start_date).days > MAX_CUSTOM_DAYS:
            raise HTTPException(
                status_code=400,
                detail=f"Custom range cannot be longer than {MAX_CUSTOM_DAYS} days"
            )
        return DateRange(period=period, start_date=start_date, end_date=end_date)

    anchor = anchor_date or datetime.now(IST).date()

    if period == "daily":
        start, end = anchor, anchor
    elif period == "weekly":
        start = anchor - timedelta(days=anchor.weekday())
        end = start + timedelta(days=6)
    else:
        start = anchor.replace(day=1)
        end = anchor.replace(day=calendar.monthrange(anchor.year, anchor.month)[1])

    return DateRange(period=period, start_date=start, end_date=end)


def employee_stats_query(db: Session, date_range: DateRange):
    """One grouped query: visit counts per employee inside the date range."""
    return (
        db.query(
            EmployeeProfile.id.label("employee_id"),
            EmployeeProfile.user_id.label("user_id"),
            EmployeeProfile.employee_code.label("employee_code"),
            User.full_name.label("full_name"),
            EmployeeProfile.team_id.label("team_id"),
            Team.team_name.label("team_name"),
            EmployeeProfile.is_active.label("is_active"),
            func.count(FieldVisit.id).filter(FieldVisit.status != "draft").label("total_visits"),
            func.count(FieldVisit.id).filter(FieldVisit.status == "approved").label("approved_visits"),
            func.count(FieldVisit.id).filter(FieldVisit.status == "submitted").label("pending_visits"),
            func.count(FieldVisit.id).filter(FieldVisit.status == "rejected").label("rejected_visits"),
            func.count(FieldVisit.id)
            .filter(FieldVisit.status == "correction_requested")
            .label("correction_requested_visits"),
        )
        .join(User, User.id == EmployeeProfile.user_id)
        .outerjoin(Team, Team.id == EmployeeProfile.team_id)
        .filter(
            EmployeeProfile.is_active.is_(True),
            User.is_active.is_(True),
            User.role == "employee",
            or_(EmployeeProfile.team_id.is_(None), Team.is_active.is_(True)),
        )
        .outerjoin(
            FieldVisit,
            and_(
                FieldVisit.employee_user_id == EmployeeProfile.user_id,
                FieldVisit.visit_date >= date_range.start_date,
                FieldVisit.visit_date <= date_range.end_date,
            ),
        )
        .group_by(EmployeeProfile.id, User.full_name, Team.team_name)
    )


@router.get("/dashboard-summary", response_model=DashboardSummary)
def reports_dashboard_summary(
    date_range: DateRange = Depends(get_date_range),
    db: Session = Depends(get_db),
    user: User = Depends(admin_only),
):
    row = db.execute(
        select(
            select(func.count(EmployeeProfile.id))
            .join(User, User.id == EmployeeProfile.user_id)
            .outerjoin(Team, Team.id == EmployeeProfile.team_id)
            .where(
                EmployeeProfile.is_active.is_(True),
                User.is_active.is_(True),
                User.role == "employee",
                or_(EmployeeProfile.team_id.is_(None), Team.is_active.is_(True)),
            )
            .scalar_subquery()
            .label("total_employees"),
            select(func.count(Team.id))
            .where(Team.is_active.is_(True))
            .scalar_subquery()
            .label("total_teams"),
            select(func.count(FieldVisit.id))
            .join(EmployeeProfile, EmployeeProfile.user_id == FieldVisit.employee_user_id)
            .join(User, User.id == EmployeeProfile.user_id)
            .outerjoin(Team, Team.id == EmployeeProfile.team_id)
            .where(
                FieldVisit.status == "approved",
                FieldVisit.visit_date >= date_range.start_date,
                FieldVisit.visit_date <= date_range.end_date,
                EmployeeProfile.is_active.is_(True),
                User.is_active.is_(True),
                User.role == "employee",
                or_(EmployeeProfile.team_id.is_(None), Team.is_active.is_(True)),
            )
            .scalar_subquery()
            .label("approved_visits"),
        )
    ).one()

    return DashboardSummary(
        date_range=date_range,
        total_employees=row.total_employees,
        total_teams=row.total_teams,
        approved_visits=row.approved_visits,
    )


@router.get("/employee-performance", response_model=EmployeePerformanceReport)
def employee_performance(
    team_id: Optional[int] = Query(None, description="Filter by team"),
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    date_range: DateRange = Depends(get_date_range),
    db: Session = Depends(get_db),
    user: User = Depends(any_role),
):
    query = employee_stats_query(db, date_range)

    if user.role == "employee":
        query = query.filter(EmployeeProfile.user_id == user.id)
    elif user.role == "team_lead":
        query = query.filter(Team.team_lead_user_id == user.id)
    if team_id is not None:
        query = query.filter(EmployeeProfile.team_id == team_id)

    total = query.count()
    rows = query.order_by(User.full_name).offset(skip).limit(limit).all()

    return EmployeePerformanceReport(
        date_range=date_range,
        total=total,
        skip=skip,
        limit=limit,
        items=[EmployeePerformanceItem.model_validate(r._asdict()) for r in rows],
    )


@router.get("/team-performance", response_model=TeamPerformanceReport)
def team_performance(
    team_id: Optional[int] = Query(None, description="Filter by team"),
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    date_range: DateRange = Depends(get_date_range),
    db: Session = Depends(get_db),
    user: User = Depends(admin_or_team_lead),
):
    teams_query = db.query(Team).filter(Team.is_active.is_(True))
    if user.role == "team_lead":
        teams_query = teams_query.filter(Team.team_lead_user_id == user.id)
    if team_id is not None:
        teams_query = teams_query.filter(Team.id == team_id)

    total = teams_query.count()
    teams = teams_query.order_by(Team.team_name).offset(skip).limit(limit).all()

    members_by_team = defaultdict(list)
    if teams:
        rows = (
            employee_stats_query(db, date_range)
            .filter(EmployeeProfile.team_id.in_([t.id for t in teams]))
            .order_by(User.full_name)
            .all()
        )
        for r in rows:
            members_by_team[r.team_id].append(
                EmployeePerformanceItem.model_validate(r._asdict())
            )

    items = []
    for team in teams:
        members = members_by_team.get(team.id, [])
        items.append(
            TeamPerformanceItem(
                team_id=team.id,
                team_name=team.team_name,
                team_lead_user_id=team.team_lead_user_id,
                employee_count=len(members),
                total_visits=sum(m.total_visits for m in members),
                total_approved_visits=sum(m.approved_visits for m in members),
                employees=members,
            )
        )

    return TeamPerformanceReport(
        date_range=date_range, total=total, skip=skip, limit=limit, items=items
    )

@router.get("/employee-performance/export.csv")
def export_employee_performance_csv(
    team_id: Optional[int] = Query(None),
    date_range: DateRange = Depends(get_date_range),
    db: Session = Depends(get_db),
    user: User = Depends(any_role),
):
    query = employee_stats_query(db, date_range)
    if user.role == "employee":
        query = query.filter(EmployeeProfile.user_id == user.id)
    elif user.role == "team_lead":
        query = query.filter(Team.team_lead_user_id == user.id)
    if team_id is not None:
        query = query.filter(EmployeeProfile.team_id == team_id)

    output = StringIO()
    writer = csv.writer(output)
    writer.writerow([
        "employee_id", "employee_code", "employee_name", "team_id", "team_name",
        "total_visits", "approved_visits", "pending_visits", "rejected_visits",
        "correction_requested_visits",
    ])
    def safe_csv_text(value):
        text_value = "" if value is None else str(value)
        if text_value.startswith(("=", "+", "-", "@", "\\t", "\\r")):
            return "'" + text_value
        return text_value

    for row in query.order_by(User.full_name).all():
        writer.writerow([
            row.employee_id, safe_csv_text(row.employee_code),
            safe_csv_text(row.full_name), row.team_id,
            safe_csv_text(row.team_name), row.total_visits, row.approved_visits,
            row.pending_visits, row.rejected_visits, row.correction_requested_visits,
        ])

    output.seek(0)
    filename = f"employee-performance-{date_range.start_date}-{date_range.end_date}.csv"
    return StreamingResponse(
        iter([output.getvalue()]),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@router.get("/team-performance/export.csv")
def export_team_performance_csv(
    team_id: Optional[int] = Query(None),
    date_range: DateRange = Depends(get_date_range),
    db: Session = Depends(get_db),
    user: User = Depends(admin_or_team_lead),
):
    teams_query = db.query(Team).filter(Team.is_active.is_(True))
    if user.role == "team_lead":
        teams_query = teams_query.filter(Team.team_lead_user_id == user.id)
    if team_id is not None:
        teams_query = teams_query.filter(Team.id == team_id)
    teams = teams_query.order_by(Team.team_name).all()

    output = StringIO()
    writer = csv.writer(output)
    writer.writerow([
        "team_id", "team_name", "team_lead_user_id", "employee_count",
        "total_visits", "approved_visits", "pending_visits", "rejected_visits",
    ])
    for team in teams:
        rows = employee_stats_query(db, date_range).filter(
            EmployeeProfile.team_id == team.id
        ).all()
        writer.writerow([
            team.id, safe_csv_text(team.team_name), team.team_lead_user_id, len(rows),
            sum(row.total_visits for row in rows),
            sum(row.approved_visits for row in rows),
            sum(row.pending_visits for row in rows),
            sum(row.rejected_visits for row in rows),
        ])

    output.seek(0)
    filename = f"team-performance-{date_range.start_date}-{date_range.end_date}.csv"
    return StreamingResponse(
        iter([output.getvalue()]),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )
