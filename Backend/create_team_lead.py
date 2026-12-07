
from getpass import getpass

from app.database import SessionLocal
from app.models.user import User
from app.models.team_lead import TeamLeadProfile
from app.core.security import hash_password


db = SessionLocal()

try:
    email = input("Team Lead email: ").strip().lower()

    existing_user = db.query(User).filter(
        User.email == email
    ).first()

    if existing_user:
        print("This email already exists.")
        print("User ID:", existing_user.id)
        print("Role:", existing_user.role)

    else:
        password = getpass("Create Team Lead password: ")
        confirm_password = getpass("Confirm password: ")

        if password != confirm_password:
            print("Passwords do not match.")

        elif len(password) < 8:
            print("Password must contain at least 8 characters.")

        else:
            team_lead = User(
                full_name="METS Team Lead",
                email=email,
                hashed_password=hash_password(password),
                role="team_lead",
                is_active=True
            )

            db.add(team_lead)
            db.flush()

            profile = TeamLeadProfile(
                user_id=team_lead.id,
                team_lead_code=f"TL{team_lead.id:04d}",
                is_active=True
            )

            db.add(profile)
            db.commit()

            print("Team Lead account created successfully.")
            print("Team Lead User ID:", team_lead.id)

finally:
    db.close()
