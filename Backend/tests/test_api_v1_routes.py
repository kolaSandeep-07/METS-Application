from app.main import app


def test_prd_api_groups_are_available_under_v1_and_legacy_paths():
    paths = {route.path for route in app.routes}

    expected_paths = (
        "/auth/login",
        "/api/v1/auth/login",
        "/attendance/check-in",
        "/api/v1/attendance/check-in",
        "/tracking/start",
        "/api/v1/tracking/start",
        "/visits",
        "/api/v1/visits",
        "/approvals/pending",
        "/api/v1/approvals/pending",
        "/targets",
        "/api/v1/targets",
        "/payroll/salary-structures",
        "/api/v1/payroll/salary-structures",
        "/auth/me",
        "/api/v1/auth/me",
    )

    missing = [path for path in expected_paths if path not in paths]
    assert not missing, f"Missing expected API paths: {missing}"
