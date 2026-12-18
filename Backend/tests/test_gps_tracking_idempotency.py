from types import SimpleNamespace

from app.routers import gps_tracking


class ExistingSessionQuery:
    def __init__(self, session):
        self.session = session

    def filter(self, *_conditions):
        return self

    def first(self):
        return self.session


class ReadOnlyDB:
    def __init__(self, session):
        self.session = session
        self.added = []
        self.committed = False

    def query(self, _model):
        return ExistingSessionQuery(self.session)

    def add(self, value):
        self.added.append(value)

    def commit(self):
        self.committed = True


def test_start_tracking_returns_existing_session_without_creating_duplicate(monkeypatch):
    existing = SimpleNamespace(id=42, employee_id=7, is_active=True)
    db = ReadOnlyDB(existing)

    monkeypatch.setattr(
        gps_tracking,
        "get_employee",
        lambda _db, _user_id: SimpleNamespace(id=7),
    )
    monkeypatch.setattr(
        gps_tracking,
        "require_active_attendance",
        lambda _db, _employee_id: SimpleNamespace(id=11),
    )

    result = gps_tracking.start_tracking(
        db=db,
        current_user=SimpleNamespace(id=99),
    )

    assert result is existing
    assert db.added == []
    assert db.committed is False
