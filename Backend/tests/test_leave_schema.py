from datetime import date

import pytest
from pydantic import ValidationError

from app.schemas.leave import LeaveCreate


def test_leave_create_trims_user_text():
    request = LeaveCreate(
        leave_type="  Annual  ",
        start_date=date(2026, 12, 21),
        end_date=date(2026, 12, 22),
        reason="  Family commitment  ",
    )

    assert request.leave_type == "Annual"
    assert request.reason == "Family commitment"


@pytest.mark.parametrize("field", ["leave_type", "reason"])
def test_leave_create_rejects_whitespace_only_text(field):
    values = {
        "leave_type": "Annual",
        "start_date": date(2026, 12, 21),
        "end_date": date(2026, 12, 22),
        "reason": "Family commitment",
    }
    values[field] = "   "

    with pytest.raises(ValidationError):
        LeaveCreate(**values)


def test_leave_create_rejects_reversed_dates():
    with pytest.raises(ValidationError):
        LeaveCreate(
            leave_type="Annual",
            start_date=date(2026, 12, 23),
            end_date=date(2026, 12, 22),
            reason="Family commitment",
        )
