from datetime import date
from decimal import Decimal

import pytest
from pydantic import ValidationError

from app.schemas.payroll import (
    PayrollHoldRequest, PayrollPaymentCreate, PayrollPeriodCreate,
    PayrollReversalRequest, PayrollVerificationResponse, SalaryAssignmentCreate, SalaryStructureCreate,
)


def test_salary_structure_accepts_configurable_components():
    payload = SalaryStructureCreate(
        name="Standard Sales", effective_from=date(2026, 1, 1),
        components=[{"code":"HRA","name":"House Rent Allowance","component_type":"earning",
                     "calculation_type":"percentage","value":"20","percentage_of":"BASIC"}],
    )
    assert payload.components[0].code == "HRA"
    assert payload.components[0].value == Decimal("20")


def test_incentive_component_requires_explicit_eligibility_policy():
    with pytest.raises(ValidationError):
        SalaryStructureCreate(
            name="No incentive policy", effective_from=date(2026,1,1),
            components=[{"code":"VISIT_INC","name":"Visit incentive","component_type":"incentive",
                         "calculation_type":"fixed","value":"1000"}],
        )


def test_incentive_component_accepts_configured_threshold_and_cap():
    payload = SalaryStructureCreate(
        name="Configured incentive", effective_from=date(2026,1,1),
        components=[{"code":"VISIT_INC","name":"Visit incentive","component_type":"incentive",
                     "calculation_type":"fixed","value":"1000",
                     "eligibility":{"metric":"visits","minimum_achievement_percentage":80},
                     "cap_amount":"1000"}],
    )
    assert payload.components[0].eligibility["minimum_achievement_percentage"] == 80


def test_salary_structure_rejects_duplicate_component_codes():
    component = {"code":"HRA","name":"House Rent Allowance","component_type":"earning",
                 "calculation_type":"fixed","value":"1000"}
    with pytest.raises(ValidationError):
        SalaryStructureCreate(name="Duplicate", effective_from=date(2026,1,1),
                              components=[component,component])


def test_salary_structure_rejects_invalid_effective_dates():
    with pytest.raises(ValidationError):
        SalaryStructureCreate(name="Invalid dates", effective_from=date(2026,2,1),
                              effective_to=date(2026,1,31))


def test_salary_assignment_rejects_negative_base_salary():
    with pytest.raises(ValidationError):
        SalaryAssignmentCreate(employee_id=1,salary_structure_id=1,base_salary="-1",
                               effective_from=date(2026,1,1))


def test_salary_assignment_rejects_invalid_effective_dates():
    with pytest.raises(ValidationError):
        SalaryAssignmentCreate(employee_id=1,salary_structure_id=1,base_salary="25000",
                               effective_from=date(2026,2,1),effective_to=date(2026,1,31))


def test_salary_assignment_rejects_invalid_component_override_code():
    with pytest.raises(ValidationError):
        SalaryAssignmentCreate(employee_id=1,salary_structure_id=1,base_salary="25000",
                               effective_from=date(2026,1,1),component_overrides={"basic salary":"1000"})


def test_salary_assignment_accepts_component_code_override():
    payload = SalaryAssignmentCreate(employee_id=1,salary_structure_id=1,base_salary="25000",
                                     effective_from=date(2026,1,1),component_overrides={"HRA":"1000"})
    assert payload.component_overrides == {"HRA": Decimal("1000")}


def test_payroll_period_rejects_invalid_date_order_and_unbounded_period():
    with pytest.raises(ValidationError):
        PayrollPeriodCreate(period_start=date(2026,2,1),period_end=date(2026,1,1))
    with pytest.raises(ValidationError):
        PayrollPeriodCreate(period_start=date(2026,1,1),period_end=date(2026,4,1))


def test_payroll_payment_requires_timezone():
    with pytest.raises(ValidationError):
        PayrollPaymentCreate(amount="1000",payment_method="bank",
                             payment_reference="TXN-1",paid_at="2026-12-01T10:00:00")


def test_payroll_hold_and_reversal_require_reasons():
    with pytest.raises(ValidationError):
        PayrollHoldRequest(reason=" ")
    with pytest.raises(ValidationError):
        PayrollReversalRequest(reason="ok")


def test_team_lead_verification_response_does_not_expose_pay_information():
    fields = set(PayrollVerificationResponse.model_fields)
    assert "performance_snapshot" in fields
    assert "attendance_snapshot" in fields
    assert "leave_snapshot" in fields
    assert "net_pay" not in fields
    assert "earnings" not in fields
    assert "deductions" not in fields
