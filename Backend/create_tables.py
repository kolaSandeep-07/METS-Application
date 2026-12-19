from app.database import Base, engine

import app.models.user
import app.models.employee
import app.models.team_lead
import app.models.team_lead_attendance
import app.models.team
import app.models.attendance
import app.models.leave
import app.models.customer
import app.models.retailer
import app.models.visit
import app.models.evidence
import app.models.approval
import app.models.target
import app.models.notification
import app.models.face_enrollment
import app.models.audit_log
import app.models.gps_tracking
import app.models.attendance_correction
import app.models.payroll

Base.metadata.create_all(bind=engine)

print("All tables created successfully!")