
from app.database import Base, engine
from app.models import User
from app.models.employee import EmployeeProfile
from app.models.team_lead import TeamLeadProfile


# Create tables defined by registered models
Base.metadata.create_all(bind=engine)

print("Tables created successfully!")
