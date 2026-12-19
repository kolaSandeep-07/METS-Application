from app.database import Base, engine

# Import existing models so SQLAlchemy registers their tables
from app.models.user import User
from app.models.team import Team
from app.models.employee import EmployeeProfile
from app.models.team_lead import TeamLeadProfile
from app.models.attendance import Attendance

# Import new GPS models
from app.models.gps_tracking import TrackingSession, GPSLocation

# Create missing tables
Base.metadata.create_all(bind=engine)

print("GPS tracking tables created successfully.")