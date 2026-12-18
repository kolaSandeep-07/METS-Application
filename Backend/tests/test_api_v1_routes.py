from app.main import app


def test_prd_api_groups_are_available_under_v1_only():
    paths = set(app.openapi()["paths"])

    expected_paths = (
        "/api/v1/auth/login",
        "/api/v1/attendance/check-in",
        "/api/v1/tracking/start",
        "/api/v1/visits",
        "/api/v1/approvals/pending",
        "/api/v1/targets",
        "/api/v1/payroll/salary-structures",
        "/api/v1/auth/me",
    )
    legacy_paths = (
        "/auth/login",
        "/attendance/check-in",
        "/tracking/start",
        "/visits",
        "/approvals/pending",
        "/targets",
        "/payroll/salary-structures",
        "/auth/me",
    )

    missing = [path for path in expected_paths if path not in paths]
    assert not missing, f"Missing expected versioned API paths: {missing}"

    duplicated = [path for path in legacy_paths if path in paths]
    assert not duplicated, f"Unexpected unversioned duplicate API paths: {duplicated}"
