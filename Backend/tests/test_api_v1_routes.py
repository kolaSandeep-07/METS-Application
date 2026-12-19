from app.main import app


def test_prd_api_groups_are_available_under_v1_only():
    # app is wrapped by CORSMiddleware to preserve CORS headers on unhandled 500s.
    fastapi_app = getattr(app, "app", app)
    paths = set(fastapi_app.openapi()["paths"])

    expected_paths = (
        "/api/v1/auth/login",
        "/api/v1/attendance/check-in",
        "/api/v1/tracking/start",
        "/api/v1/visits",
        "/api/v1/approvals/pending",
        "/api/v1/targets",
        "/api/v1/targets/achievement",
        "/api/v1/notifications",
        "/api/v1/notifications/{notification_id}",
        "/api/v1/payroll/salary-structures",
        "/api/v1/payroll/periods",
        "/api/v1/payroll/team/pending",
        "/api/v1/payroll/me/statements",
        "/api/v1/payroll/periods/{period_id}/report.csv",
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
