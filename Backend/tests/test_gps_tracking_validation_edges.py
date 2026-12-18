"""Boundary tests for GPS payload validation used by live and offline tracking."""

from datetime import datetime, timedelta, timezone

import pytest
from pydantic import ValidationError

from app.schemas.gps_tracking import GPSLocationRequest


@pytest.mark.parametrize(
    ("field", "value"),
    [
        ("accuracy", -0.01),
        ("speed", -0.01),
    ],
)
def test_gps_rejects_negative_measurements(field, value):
    with pytest.raises(ValidationError):
        GPSLocationRequest(
            latitude=0,
            longitude=0,
            **{field: value},
        )


def test_gps_accepts_coordinate_and_measurement_boundaries():
    payload = GPSLocationRequest(
        latitude=-90,
        longitude=180,
        accuracy=0,
        speed=0,
    )

    assert payload.latitude == -90
    assert payload.longitude == 180
    assert payload.accuracy == 0
    assert payload.speed == 0


def test_gps_accepts_non_utc_timezone_for_offline_timestamp():
    offset_timestamp = datetime(
        2026, 12, 18, 9, 0,
        tzinfo=timezone(timedelta(hours=5, minutes=30)),
    )

    payload = GPSLocationRequest(
        latitude=17.385,
        longitude=78.4867,
        recorded_at=offset_timestamp,
    )

    assert payload.recorded_at == offset_timestamp
    assert payload.recorded_at.utcoffset() == timedelta(hours=5, minutes=30)
