from types import SimpleNamespace

import pytest
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from app.core.dependencies import get_current_user, require_roles


app = FastAPI(title="METS RBAC Test API")


@app.get("/test/employee")
def employee_endpoint(current_user=Depends(require_roles("employee"))):
    return {"role": current_user.role}


@app.get("/test/team-lead")
def team_lead_endpoint(current_user=Depends(require_roles("team_lead"))):
    return {"role": current_user.role}


@app.get("/test/admin")
def admin_endpoint(current_user=Depends(require_roles("admin"))):
    return {"role": current_user.role}


@pytest.mark.parametrize(
    ("user_role", "required_role", "path"),
    [
        (user_role, required_role, path)
        for user_role in ("employee", "team_lead", "admin")
        for required_role, path in (
            ("employee", "/test/employee"),
            ("team_lead", "/test/team-lead"),
            ("admin", "/test/admin"),
        )
    ],
)
def test_role_access_matrix(user_role, required_role, path):
    app.dependency_overrides[get_current_user] = (
        lambda role=user_role: SimpleNamespace(role=role)
    )
    try:
        with TestClient(app) as client:
            response = client.get(path)
        expected = 200 if user_role == required_role else 403
        assert response.status_code == expected
    finally:
        app.dependency_overrides.clear()
