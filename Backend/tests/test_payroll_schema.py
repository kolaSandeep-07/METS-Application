from datetime import date
from decimal import Decimal

import pytest
from pydantic import ValidationError

from app.schemas.payroll import SalaryAssignmentCreate, SalaryStructureCreate


def test_salary_structure_accepts_configurable_components():
    payload = SalaryStructureCreate(
        name="Standard Sales",
        effective_from=date(2026, 1, 1),
        components=[
            {
                "code": "HRA",
                "name": "House Rent Allowance",
                "component_type": "earning",
                "calculation_type": "percentage",
                "value": "20",
                "percentage_of": "BASIC",
            }
        ],
    )
    assert payload.components[0].code == "HRA"
    assert payload.components[0].value == Decimal("20")


def test_salary_structure_rejects_duplicate_component_codes():
    component = {
        "code": "HRA",
        "name": "House Rent Allowance",
        "component_type": "earning",
        "calculation_type": "fixed",
        "value": "1000",
    }
    with pytest.raises(ValidationError):
        SalaryStructureCreate(
            name="Duplicate components",
            effective_from=date(2026, 1, 1),
            components=[component, component],
        )


def test_salary_structure_rejects_invalid_effective_dates():
    with pytest.raises(ValidationError):
        SalaryStructureCreate(
            name="Invalid dates",
            effective_from=date(2026, 2, 1),
            effective_to=date(2026, 1, 31),
        )


def test_salary_assignment_rejects_negative_base_salary():
    with pytest.raises(ValidationError):
        SalaryAssignmentCreate(
            employee_id=1,
            salary_structure_id=1,
            base_salary="-1",
            effective_from=date(2026, 1, 1),
        )


def test_salary_assignment_rejects_invalid_effective_dates():
    with pytest.raises(ValidationError):
        SalaryAssignmentCreate(
            employee_id=1,
            salary_structure_id=1,
            base_salary="25000",
            effective_from=date(2026, 2, 1),
            effective_to=date(2026, 1, 31),
        )



def test_salary_assignment_rejects_invalid_component_override_code():
    with pytest.raises(ValidationError):
        SalaryAssignmentCreate(
            employee_id=1,
            salary_structure_id=1,
            base_salary="25000",
            effective_from=date(2026, 1, 1),
            component_overrides={"basic salary": "1000"},
        )


def test_salary_assignment_accepts_component_code_override():
    payload = SalaryAssignmentCreate(
        employee_id=1,
        salary_structure_id=1,
        base_salary="25000",
        effective_from=date(2026, 1, 1),
        component_overrides={"HRA": "1000"},
    )
    assert payload.component_overrides == {"HRA": Decimal("1000")}
