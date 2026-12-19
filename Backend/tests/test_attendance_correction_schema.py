from datetime import datetime, timezone

import pytest
from pydantic import ValidationError

from app.schemas.attendance_correction import AttendanceCorrectionCreate


def test_correction_requires_at_least_one_changed_time():
    with pytest.raises(ValidationError):
        AttendanceCorrectionCreate(
            attendance_id=1,
            reason="Forgot to check out",
        )


def test_correction_accepts_single_proposed_time():
    request = AttendanceCorrectionCreate(
        attendance_id=1,
        proposed_check_out=datetime(2026, 12, 18, 12, 0, tzinfo=timezone.utc),
        reason="Forgot to check out",
    )
    assert request.attendance_id == 1
    assert request.proposed_check_in is None


def test_correction_rejects_checkout_before_checkin():
    with pytest.raises(ValidationError):
        AttendanceCorrectionCreate(
            attendance_id=1,
            proposed_check_in=datetime(2026, 12, 18, 12, 0, tzinfo=timezone.utc),
            proposed_check_out=datetime(2026, 12, 18, 11, 0, tzinfo=timezone.utc),
            reason="Correcting wrong times",
        )


def test_correction_rejects_blank_reason():
    with pytest.raises(ValidationError):
        AttendanceCorrectionCreate(
            attendance_id=1,
            proposed_check_in=datetime(2026, 12, 18, 9, 0, tzinfo=timezone.utc),
            reason="     ",
        )


def test_correction_rejects_timezone_naive_timestamp():
    with pytest.raises(ValidationError):
        AttendanceCorrectionCreate(
            attendance_id=1,
            proposed_check_in=datetime(2026, 12, 18, 9, 0),
            reason="Correcting check-in time",
        )
