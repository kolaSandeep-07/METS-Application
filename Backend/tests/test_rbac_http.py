
from types import SimpleNamespace

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from app.core.dependencies import (
    get_current_user,
    require_roles
)


# Create a separate test application.
# This does not modify the production FastAPI application.
app = FastAPI(title="METS RBAC Test API")


# Employee-only endpoint
@app.get("/test/employee")
def employee_endpoint(
    current_user=Depends(require_roles("employee"))
):
    return {
        "message": "Employee access granted",
        "role": current_user.role
    }


# Team Lead-only endpoint
@app.get("/test/team-lead")
def team_lead_endpoint(
    current_user=Depends(require_roles("team_lead"))
):
    return {
        "message": "Team Lead access granted",
        "role": current_user.role
    }


# Admin-only endpoint
@app.get("/test/admin")
def admin_endpoint(
    current_user=Depends(require_roles("admin"))
):
    return {
        "message": "Admin access granted",
        "role": current_user.role
    }


# Test every role against every protected endpoint
def run_rbac_tests():

    endpoints = {
        "employee": "/test/employee",
        "team_lead": "/test/team-lead",
        "admin": "/test/admin"
    }

    total_tests = 0

    for user_role in endpoints:

        # Simulate the currently authenticated user.
        # This bypasses JWT and database lookup for this test only.
        app.dependency_overrides[get_current_user] = (
            lambda role=user_role: SimpleNamespace(role=role)
        )

        with TestClient(app) as client:

            for required_role, endpoint in endpoints.items():

                response = client.get(endpoint)

                expected_status = (
                    200 if user_role == required_role else 403
                )

                assert response.status_code == expected_status, (
                    f"FAILED: {user_role} -> {required_role}. "
                    f"Expected {expected_status}, "
                    f"received {response.status_code}"
                )

                print(
                    f"PASS: {user_role} -> {required_role}: "
                    f"HTTP {response.status_code}"
                )

                total_tests += 1

        app.dependency_overrides.clear()

    print(f"\nAll {total_tests} HTTP RBAC tests passed!")


if __name__ == "__main__":
    run_rbac_tests()
