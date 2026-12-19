import pytest
from fastapi import HTTPException

from app.routers.attendance import check_in, check_out
from app.schemas.attendance import AttendanceActionRequest


@pytest.mark.parametrize("handler", [check_in, check_out])
def test_legacy_attendance_write_fails_closed_without_face_provider(handler):
    """Legacy attendance endpoints must never write attendance without face+liveness."""
    request = AttendanceActionRequest(latitude=16.5, longitude=80.6)

    with pytest.raises(HTTPException) as exc_info:
        # The provider gate is intentionally evaluated before any DB operation.
        handler(request=request, db=None, current_user=None)

    assert exc_info.value.status_code == 503
    assert "Face verification is not configured" in str(exc_info.value.detail)


def test_face_provider_is_not_silently_simulated():
    from app.core.face_verification import get_face_provider

    with pytest.raises(HTTPException) as exc_info:
        get_face_provider()

    assert exc_info.value.status_code == 503
