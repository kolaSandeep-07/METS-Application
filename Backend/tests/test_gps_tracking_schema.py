from datetime import datetime, timezone

import pytest
from pydantic import ValidationError

from app.schemas.gps_tracking import GPSLocationRequest


def test_gps_location_accepts_valid_coordinates_and_aware_timestamp():
    request = GPSLocationRequest(
        latitude=17.385,
        longitude=78.4867,
        accuracy=12.5,
        speed=1.2,
        recorded_at=datetime(2026, 12, 18, 9, 0, tzinfo=timezone.utc),
    )
    assert request.latitude == 17.385
    assert request.recorded_at.tzinfo is not None


@pytest.mark.parametrize(
    ("latitude", "longitude"),
    [(91, 0), (-91, 0), (0, 181), (0, -181)],
)
def test_gps_location_rejects_out_of_range_coordinates(latitude, longitude):
    with pytest.raises(ValidationError):
        GPSLocationRequest(latitude=latitude, longitude=longitude)


def test_gps_location_rejects_timezone_naive_offline_timestamp():
    with pytest.raises(ValidationError):
        GPSLocationRequest(
            latitude=17.385,
            longitude=78.4867,
            recorded_at=datetime(2026, 12, 18, 9, 0),
        )
