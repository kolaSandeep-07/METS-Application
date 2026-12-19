import csv
import json
from io import StringIO
from datetime import date, datetime, timezone
from decimal import Decimal, ROUND_HALF_UP

from fastapi import APIRouter, Depends, HTTPException, Query
from fastapi.responses import StreamingResponse
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.core.dependencies import get_db, require_roles
from app.models.attendance import Attendance
from app.models.employee import EmployeeProfile
from app.models.leave import LeaveRequest
from app.models.payroll import (
    EmployeeSalaryAssignment, PayrollPayment, PayrollPeriod, PayrollRecord,
    SalaryStructure,
)
from app.models.target import Target
from app.models.team import Team
from app.models.user import User
from app.models.visit import FieldVisit
from app.schemas.payroll import (
    PayrollHoldRequest, PayrollPaymentCreate, PayrollPaymentResponse,
    PayrollPeriodCreate, PayrollPeriodResponse, PayrollRecordResponse,
    PayrollReversalRequest, PayrollVerificationResponse, SalaryAssignmentCreate, SalaryAssignmentResponse,
    SalaryStructureCreate, SalaryStructureResponse,
)

router = APIRouter(prefix="/payroll", tags=["Payroll"])
admin_only = require_roles("admin")
team_lead_only = require_roles("team_lead")
employee_only = require_roles("employee")
CENT = Decimal("0.01")


def money(value):
    return Decimal(str(value)).quantize(CENT, rounding=ROUND_HALF_UP)


def safe_csv_text(value):
    text_value = "" if value is None else str(value)
    if text_value.startswith(("=", "+", "-", "@", "\t", "\r")):
        return "'" + text_value
    return text_value


def _period_or_404(db, period_id):
    period = db.query(PayrollPeriod).filter(PayrollPeriod.id == period_id).first()
    if not period:
        raise HTTPException(status_code=404, detail="Payroll period not found")
    return period


def _record_or_404(db, record_id):
    record = db.query(PayrollRecord).filter(PayrollRecord.id == record_id).first()
    if not record:
        raise HTTPException(status_code=404, detail="Payroll record not found")
    return {**{column.name: getattr(record, column.name) for column in record.__table__.columns},
            "period_start": period.period_start, "period_end": period.period_end}


def _team_for_lead(db, user_id):
    return db.query(Team).filter(
        Team.team_lead_user_id == user_id, Team.is_active.is_(True)
    ).first()


@router.post("/salary-structures", response_model=SalaryStructureResponse, status_code=201)
def create_salary_structure(data: SalaryStructureCreate, db: Session = Depends(get_db),
                            current_user: User = Depends(admin_only)):
    if db.query(SalaryStructure.id).filter(SalaryStructure.name == data.name).first():
        raise HTTPException(status_code=409, detail="Salary structure name already exists")
    structure = SalaryStructure(**data.model_dump(mode="json"), created_by=current_user.id)
    db.add(structure)
    db.commit()
    db.refresh(structure)
    return structure


@router.get("/salary-structures", response_model=list[SalaryStructureResponse])
def list_salary_structures(active_only: bool = True, skip: int = Query(0, ge=0),
                           limit: int = Query(50, ge=1, le=200), db: Session = Depends(get_db),
                           current_user: User = Depends(admin_only)):
    query = db.query(SalaryStructure)
    if active_only:
        query = query.filter(SalaryStructure.is_active.is_(True))
    return query.order_by(SalaryStructure.created_at.desc()).offset(skip).limit(limit).all()


@router.post("/salary-assignments", response_model=SalaryAssignmentResponse, status_code=201)
def assign_employee_salary(data: SalaryAssignmentCreate, db: Session = Depends(get_db),
                           current_user: User = Depends(admin_only)):
    employee = (
        db.query(EmployeeProfile)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(EmployeeProfile.id == data.employee_id, EmployeeProfile.is_active.is_(True),
                User.is_active.is_(True), User.role == "employee").first()
    )
    if not employee:
        raise HTTPException(status_code=404, detail="Active employee not found")
    structure = db.query(SalaryStructure).filter(
        SalaryStructure.id == data.salary_structure_id, SalaryStructure.is_active.is_(True)
    ).first()
    if not structure:
        raise HTTPException(status_code=404, detail="Active salary structure not found")
    allowed = {c.get("code") for c in (structure.components or []) if isinstance(c, dict)}
    unknown = set(data.component_overrides) - allowed
    if unknown:
        raise HTTPException(status_code=422, detail={
            "message": "Salary overrides contain components not defined by the selected structure",
            "unknown_component_codes": sorted(unknown),
        })
    if data.effective_from < structure.effective_from or (
        structure.effective_to and (data.effective_to is None or data.effective_to > structure.effective_to)
    ):
        raise HTTPException(status_code=422, detail="Salary assignment dates must fall within the salary structure effective dates")
    overlap = db.query(EmployeeSalaryAssignment.id).filter(
        EmployeeSalaryAssignment.employee_id == data.employee_id,
        EmployeeSalaryAssignment.effective_from <= (data.effective_to or date.max),
        or_(EmployeeSalaryAssignment.effective_to.is_(None),
            EmployeeSalaryAssignment.effective_to >= data.effective_from),
    )
    if overlap.first():
        raise HTTPException(status_code=409, detail="An overlapping salary assignment already exists")
    assignment = EmployeeSalaryAssignment(**data.model_dump(mode="json"), created_by=current_user.id)
    db.add(assignment)
    db.commit()
    db.refresh(assignment)
    return assignment


@router.get("/salary-assignments", response_model=list[SalaryAssignmentResponse])
def list_salary_assignments(employee_id: int | None = Query(default=None, gt=0),
                             skip: int = Query(0, ge=0), limit: int = Query(50, ge=1, le=200),
                             db: Session = Depends(get_db), current_user: User = Depends(admin_only)):
    query = db.query(EmployeeSalaryAssignment)
    if employee_id is not None:
        query = query.filter(EmployeeSalaryAssignment.employee_id == employee_id)
    return query.order_by(EmployeeSalaryAssignment.effective_from.desc(),
                          EmployeeSalaryAssignment.id.desc()).offset(skip).limit(limit).all()


@router.post("/periods", response_model=PayrollPeriodResponse, status_code=201)
def create_payroll_period(data: PayrollPeriodCreate, db: Session = Depends(get_db),
                           current_user: User = Depends(admin_only)):
    existing = db.query(PayrollPeriod).filter(
        PayrollPeriod.period_start == data.period_start,
        PayrollPeriod.period_end == data.period_end,
    ).first()
    if existing:
        raise HTTPException(status_code=409, detail="Payroll period already exists")
    period = PayrollPeriod(**data.model_dump(), created_by=current_user.id)
    db.add(period)
    db.commit()
    db.refresh(period)
    return period


@router.get("/periods", response_model=list[PayrollPeriodResponse])
def list_payroll_periods(skip: int = Query(0, ge=0), limit: int = Query(50, ge=1, le=200),
                         db: Session = Depends(get_db), current_user: User = Depends(admin_only)):
    return db.query(PayrollPeriod).order_by(PayrollPeriod.period_start.desc()).offset(skip).limit(limit).all()


@router.post("/periods/{period_id}/calculate")
def calculate_payroll(period_id: int, db: Session = Depends(get_db),
                      current_user: User = Depends(admin_only)):
    period = _period_or_404(db, period_id)
    if period.status != "draft":
        raise HTTPException(status_code=409, detail="Only a draft payroll period can be calculated")
    existing_records = db.query(PayrollRecord).filter(
        PayrollRecord.payroll_period_id == period.id
    ).all()
    if any(record.verification_status != "pending" or record.payment_status != "unpaid"
           for record in existing_records):
        raise HTTPException(status_code=409, detail="A verified or paid payroll snapshot cannot be recalculated")
    for record in existing_records:
        db.delete(record)
    if existing_records:
        db.flush()

    employees = (
        db.query(EmployeeProfile, User)
        .join(User, User.id == EmployeeProfile.user_id)
        .filter(EmployeeProfile.is_active.is_(True), User.is_active.is_(True), User.role == "employee")
        .order_by(EmployeeProfile.id).all()
    )
    created, skipped = [], []
    currency_seen = None
    for employee, user in employees:
        assignment = db.query(EmployeeSalaryAssignment).filter(
            EmployeeSalaryAssignment.employee_id == employee.id,
            EmployeeSalaryAssignment.effective_from <= period.period_end,
            or_(EmployeeSalaryAssignment.effective_to.is_(None),
                EmployeeSalaryAssignment.effective_to >= period.period_end),
        ).order_by(EmployeeSalaryAssignment.effective_from.desc()).first()
        if not assignment:
            skipped.append({"employee_id": employee.id, "reason": "No salary assignment effective at period end"})
            continue
        structure = db.query(SalaryStructure).filter(
            SalaryStructure.id == assignment.salary_structure_id,
            SalaryStructure.is_active.is_(True),
        ).first()
        if not structure:
            skipped.append({"employee_id": employee.id, "reason": "Salary structure is inactive or missing"})
            continue
        if currency_seen is None:
            currency_seen = structure.currency
        elif structure.currency != currency_seen:
            skipped.append({"employee_id": employee.id, "reason": "Mixed currencies are not allowed in one payroll period"})
            continue

        attendance_rows = db.query(Attendance).filter(
            Attendance.employee_id == employee.id,
            Attendance.attendance_date >= period.period_start,
            Attendance.attendance_date <= period.period_end,
        ).all()
        attendance_snapshot = {
            "days_recorded": len(attendance_rows),
            "approved_days": sum(1 for a in attendance_rows if a.is_approved or a.approval_status == "approved"),
            "pending_days": sum(1 for a in attendance_rows if a.approval_status == "pending"),
            "rejected_days": sum(1 for a in attendance_rows if a.approval_status == "rejected"),
        }
        leave_rows = db.query(LeaveRequest).filter(
            LeaveRequest.employee_id == employee.id,
            LeaveRequest.start_date <= period.period_end,
            LeaveRequest.end_date >= period.period_start,
        ).all()
        leave_snapshot = {"approved_days": 0, "pending_days": 0, "rejected_days": 0, "requests": []}
        for leave in leave_rows:
            overlap_start = max(leave.start_date, period.period_start)
            overlap_end = min(leave.end_date, period.period_end)
            overlap_days = (overlap_end - overlap_start).days + 1
            if leave.status == "approved":
                leave_snapshot["approved_days"] += overlap_days
            elif leave.status == "pending":
                leave_snapshot["pending_days"] += overlap_days
            elif leave.status == "rejected":
                leave_snapshot["rejected_days"] += overlap_days
            leave_snapshot["requests"].append({
                "leave_request_id": leave.id,
                "leave_type": leave.leave_type,
                "status": leave.status,
                "overlap_days": overlap_days,
            })
        approved_visits = db.query(FieldVisit).filter(
            FieldVisit.employee_user_id == user.id,
            FieldVisit.status == "approved",
            FieldVisit.visit_date >= period.period_start,
            FieldVisit.visit_date <= period.period_end,
        ).count()
        employee_targets = db.query(Target).filter(
            Target.is_active.is_(True), Target.metric == "visits",
            Target.assignment_type == "employee",
            Target.employee_id == employee.id,
            Target.start_date <= period.period_end,
            Target.end_date >= period.period_start,
        ).all()
        team_targets = db.query(Target).filter(
            Target.is_active.is_(True), Target.metric == "visits",
            Target.assignment_type == "team",
            Target.team_id == employee.team_id,
            Target.start_date <= period.period_end,
            Target.end_date >= period.period_start,
        ).all()
        target_total = sum((Decimal(str(t.target_value)) for t in employee_targets), Decimal("0"))
        team_target_total = sum((Decimal(str(t.target_value)) for t in team_targets), Decimal("0"))
        achievement = (Decimal(approved_visits) / target_total * Decimal("100")) if target_total > 0 else None
        performance_snapshot = {
            "approved_visits": approved_visits,
            "visits_target": str(target_total),
            "visits_achievement_percentage": str(money(achievement)) if achievement is not None else None,
            "employee_target_ids": [t.id for t in employee_targets],
            "team_visits_target_context": str(team_target_total),
            "team_target_ids": [t.id for t in team_targets],
        }

        base = money(assignment.base_salary)
        earnings = {"BASIC": str(base)}
        deductions = {}
        component_values = {"BASIC": base}
        overrides = assignment.component_overrides or {}
        for component in structure.components or []:
            if not isinstance(component, dict):
                continue
            code = component.get("code")
            if not code:
                continue
            kind = component.get("component_type")
            calc_type = component.get("calculation_type")
            value = Decimal(str(overrides.get(code, component.get("value", "0"))))
            if kind == "incentive":
                eligibility = component.get("eligibility") or {}
                metric = eligibility.get("metric")
                if metric != "visits":
                    skipped.append({"employee_id": employee.id, "reason": f"Incentive metric {metric} is not yet supported by approved performance data"})
                    earnings = None
                    break
                achieved = performance_snapshot.get(f"{metric}_achievement_percentage")
                threshold = Decimal(str(eligibility.get("minimum_achievement_percentage", "0")))
                if achieved is None or Decimal(str(achieved)) < threshold:
                    continue
            if calc_type == "percentage":
                reference = component.get("percentage_of")
                if reference not in component_values:
                    skipped.append({"employee_id": employee.id, "reason": f"Component {code} references unknown component {reference}"})
                    earnings = None
                    break
                amount = money(component_values[reference] * value / Decimal("100"))
            else:
                amount = money(value)
            cap = component.get("cap_amount")
            if cap is not None:
                amount = min(amount, money(cap))
            if kind in ("earning", "incentive"):
                earnings[code] = str(amount)
                component_values[code] = amount
            elif kind == "deduction":
                deductions[code] = str(amount)
                component_values[code] = amount
        if earnings is None:
            continue
        gross = money(sum((Decimal(v) for v in earnings.values()), Decimal("0")))
        total_deductions = money(sum((Decimal(v) for v in deductions.values()), Decimal("0")))
        net = money(gross - total_deductions)
        if net < 0:
            skipped.append({"employee_id": employee.id, "reason": "Configured deductions exceed gross earnings"})
            continue

        record = PayrollRecord(
            payroll_period_id=period.id, employee_id=employee.id,
            salary_assignment_id=assignment.id,
            salary_snapshot={
                "assignment_id": assignment.id, "structure_id": structure.id,
                "structure_name": structure.name, "currency": structure.currency,
                "base_salary": str(base), "components": structure.components,
                "component_overrides": overrides,
            },
            attendance_snapshot=attendance_snapshot,
            leave_snapshot=leave_snapshot,
            performance_snapshot=performance_snapshot,
            earnings=earnings, deductions=deductions, gross_pay=gross, net_pay=net,
        )
        db.add(record)
        created.append(employee.id)

    period.currency = currency_seen or period.currency
    period.calculation_summary = {"created_records": len(created), "skipped": skipped}
    db.commit()
    return {"period_id": period.id, "created_records": len(created), "skipped": skipped}


@router.get("/periods/{period_id}/records", response_model=list[PayrollRecordResponse])
def list_payroll_records(period_id: int, db: Session = Depends(get_db),
                         current_user: User = Depends(admin_only)):
    _period_or_404(db, period_id)
    return db.query(PayrollRecord).filter(
        PayrollRecord.payroll_period_id == period_id
    ).order_by(PayrollRecord.employee_id).all()


@router.post("/records/{record_id}/verify", response_model=PayrollVerificationResponse)
def verify_payroll_record(record_id: int, db: Session = Depends(get_db),
                          current_user: User = Depends(team_lead_only)):
    record = _record_or_404(db, record_id)
    employee = db.query(EmployeeProfile).filter(EmployeeProfile.id == record.employee_id).first()
    team = _team_for_lead(db, current_user.id)
    if not team or not employee or employee.team_id != team.id:
        raise HTTPException(status_code=404, detail="Payroll record not found in your assigned team")
    period = _period_or_404(db, record.payroll_period_id)
    if period.status != "draft" or record.verification_status != "pending":
        raise HTTPException(status_code=409, detail="Only pending records in a draft period can be verified")
    record.verification_status = "verified"
    record.verified_by = current_user.id
    record.verified_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(record)
    return {**{column.name: getattr(record, column.name) for column in record.__table__.columns},
            "period_start": period.period_start, "period_end": period.period_end}


@router.post("/periods/{period_id}/approve", response_model=PayrollPeriodResponse)
def approve_payroll_period(period_id: int, db: Session = Depends(get_db),
                           current_user: User = Depends(admin_only)):
    period = _period_or_404(db, period_id)
    records = db.query(PayrollRecord).filter(PayrollRecord.payroll_period_id == period.id).all()
    if period.status != "draft" or not records:
        raise HTTPException(status_code=409, detail="Only a calculated draft period with records can be approved")
    unverified = [r.id for r in records if r.verification_status != "verified"]
    if unverified:
        raise HTTPException(status_code=409, detail={"message": "All payroll records require Team Lead verification", "unverified_record_ids": unverified})
    skipped = (period.calculation_summary or {}).get("skipped", [])
    if skipped:
        raise HTTPException(status_code=409, detail={
            "message": "Resolve skipped employee payroll exceptions and recalculate before approval",
            "skipped": skipped,
        })
    period.status = "approved"
    period.approved_by = current_user.id
    period.approved_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(period)
    return period


@router.post("/records/{record_id}/hold", response_model=PayrollRecordResponse)
def hold_payroll_record(record_id: int, data: PayrollHoldRequest,
                        db: Session = Depends(get_db), current_user: User = Depends(admin_only)):
    record = _record_or_404(db, record_id)
    period = _period_or_404(db, record.payroll_period_id)
    if period.status != "approved" or record.payment_status != "unpaid":
        raise HTTPException(status_code=409, detail="Only unpaid records in an approved period can be held")
    record.hold_reason = data.reason.strip()
    record.held_by = current_user.id
    record.held_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(record)
    return {**{column.name: getattr(record, column.name) for column in record.__table__.columns},
            "period_start": period.period_start, "period_end": period.period_end}


@router.delete("/records/{record_id}/hold", response_model=PayrollRecordResponse)
def release_payroll_hold(record_id: int, db: Session = Depends(get_db),
                         current_user: User = Depends(admin_only)):
    record = _record_or_404(db, record_id)
    if record.payment_status != "unpaid" or not record.hold_reason:
        raise HTTPException(status_code=409, detail="This payroll record is not on hold")
    record.hold_reason = None
    record.held_by = None
    record.held_at = None
    db.commit()
    db.refresh(record)
    return {**{column.name: getattr(record, column.name) for column in record.__table__.columns},
            "period_start": period.period_start, "period_end": period.period_end}


@router.post("/records/{record_id}/payment", response_model=PayrollPaymentResponse, status_code=201)
def record_payroll_payment(record_id: int, data: PayrollPaymentCreate,
                           db: Session = Depends(get_db), current_user: User = Depends(admin_only)):
    record = _record_or_404(db, record_id)
    period = _period_or_404(db, record.payroll_period_id)
    if period.status != "approved":
        raise HTTPException(status_code=409, detail="Payroll period must be approved before payment")
    if record.hold_reason:
        raise HTTPException(status_code=409, detail="Payroll record is on hold")
    if record.payment_status != "unpaid":
        raise HTTPException(status_code=409, detail="Payroll record is not awaiting payment")
    if money(data.amount) != money(record.net_pay):
        raise HTTPException(status_code=422, detail="Payment amount must equal the approved net pay")
    if data.paid_at.tzinfo is None:
        raise HTTPException(status_code=422, detail="paid_at must include a timezone")
    payment = PayrollPayment(
        payroll_record_id=record.id, amount=money(data.amount),
        payment_method=data.payment_method, payment_reference=data.payment_reference,
        paid_at=data.paid_at, recorded_by=current_user.id,
    )
    record.payment_status = "paid"
    db.add(payment)
    db.commit()
    db.refresh(payment)
    return payment


@router.post("/records/{record_id}/reverse", response_model=PayrollPaymentResponse)
def reverse_payroll_payment(record_id: int, data: PayrollReversalRequest,
                            db: Session = Depends(get_db), current_user: User = Depends(admin_only)):
    record = _record_or_404(db, record_id)
    payment = db.query(PayrollPayment).filter(
        PayrollPayment.payroll_record_id == record.id,
        PayrollPayment.status == "paid",
    ).order_by(PayrollPayment.id.desc()).first()
    if not payment or record.payment_status != "paid":
        raise HTTPException(status_code=409, detail="No active payment exists to reverse")
    payment.status = "reversed"
    payment.reversal_reason = data.reason.strip()
    payment.reversed_by = current_user.id
    payment.reversed_at = datetime.now(timezone.utc)
    record.payment_status = "reversed"
    db.commit()
    db.refresh(payment)
    return payment



@router.get("/periods/{period_id}/report.csv")
def export_payroll_period_csv(period_id: int, db: Session = Depends(get_db),
                              current_user: User = Depends(admin_only)):
    period = _period_or_404(db, period_id)
    records = db.query(PayrollRecord).filter(
        PayrollRecord.payroll_period_id == period.id
    ).order_by(PayrollRecord.employee_id).all()
    output = StringIO()
    writer = csv.writer(output)
    writer.writerow([
        "payroll_period_id", "period_start", "period_end", "employee_profile_id",
        "gross_pay", "net_pay", "earnings_json", "deductions_json", "leave_snapshot_json",
        "verification_status", "payment_status", "hold_reason",
    ])
    for record in records:
        writer.writerow([
            period.id, period.period_start.isoformat(), period.period_end.isoformat(),
            record.employee_id, str(record.gross_pay), str(record.net_pay),
            json.dumps(record.earnings, sort_keys=True),
            json.dumps(record.deductions, sort_keys=True),
            json.dumps(record.leave_snapshot, sort_keys=True),
            record.verification_status, record.payment_status, safe_csv_text(record.hold_reason),
        ])
    output.seek(0)
    return StreamingResponse(
        iter([output.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": f"attachment; filename=mets-payroll-period-{period.id}.csv"},
    )


@router.get("/team/pending", response_model=list[PayrollVerificationResponse])
def team_pending_payroll(period_id: int | None = Query(default=None, gt=0),
                         db: Session = Depends(get_db),
                         current_user: User = Depends(team_lead_only)):
    team = _team_for_lead(db, current_user.id)
    if not team:
        raise HTTPException(status_code=404, detail="Team not found for this Team Lead")
    query = db.query(PayrollRecord).join(
        EmployeeProfile, EmployeeProfile.id == PayrollRecord.employee_id
    ).join(PayrollPeriod, PayrollPeriod.id == PayrollRecord.payroll_period_id).filter(
        EmployeeProfile.team_id == team.id,
        EmployeeProfile.is_active.is_(True),
        PayrollPeriod.status == "draft",
        PayrollRecord.verification_status == "pending",
    )
    if period_id is not None:
        query = query.filter(PayrollPeriod.id == period_id)
    return query.order_by(PayrollPeriod.period_start.desc(), PayrollRecord.employee_id).all()


@router.get("/me/statements", response_model=list[PayrollRecordResponse])
def my_salary_statements(skip: int = Query(0, ge=0), limit: int = Query(20, ge=1, le=100),
                         db: Session = Depends(get_db), current_user: User = Depends(employee_only)):
    employee = db.query(EmployeeProfile).filter(
        EmployeeProfile.user_id == current_user.id, EmployeeProfile.is_active.is_(True)
    ).first()
    if not employee:
        raise HTTPException(status_code=404, detail="Employee profile not found")
    rows = db.query(PayrollRecord, PayrollPeriod).join(
        PayrollPeriod, PayrollPeriod.id == PayrollRecord.payroll_period_id
    ).filter(
        PayrollRecord.employee_id == employee.id,
        PayrollPeriod.status == "approved",
        PayrollRecord.payment_status.in_(("paid", "reversed")),
    ).order_by(PayrollPeriod.period_start.desc()).offset(skip).limit(limit).all()
    return [{**{column.name: getattr(record, column.name) for column in record.__table__.columns},
             "period_start": period.period_start, "period_end": period.period_end}
            for record, period in rows]


@router.get("/me/statements/{record_id}", response_model=PayrollRecordResponse)
def my_salary_statement(record_id: int, db: Session = Depends(get_db),
                        current_user: User = Depends(employee_only)):
    employee = db.query(EmployeeProfile).filter(
        EmployeeProfile.user_id == current_user.id, EmployeeProfile.is_active.is_(True)
    ).first()
    record = _record_or_404(db, record_id)
    period = _period_or_404(db, record.payroll_period_id)
    if not employee or record.employee_id != employee.id or period.status != "approved" or record.payment_status not in ("paid", "reversed"):
        raise HTTPException(status_code=404, detail="Salary statement not found")
    return {**{column.name: getattr(record, column.name) for column in record.__table__.columns},
            "period_start": period.period_start, "period_end": period.period_end}
