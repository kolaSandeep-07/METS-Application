
from getpass import getpass

from app.database import SessionLocal
from app.models.user import User
from app.core.security import hash_password


db = SessionLocal()

try:
    email = input("Admin email: ").strip().lower()

    existing_user = db.query(User).filter(
        User.email == email
    ).first()

    if existing_user:
        print("This email already exists.")
        print("User ID:", existing_user.id)
        print("Role:", existing_user.role)

    else:
        password = getpass("Create Admin password: ")
        confirm_password = getpass("Confirm password: ")

        if password != confirm_password:
            print("Passwords do not match.")

        elif len(password) < 8:
            print("Password must contain at least 8 characters.")

        else:
            admin_user = User(
                full_name="METS Admin",
                email=email,
                hashed_password=hash_password(password),
                role="admin",
                is_active=True
            )

            db.add(admin_user)
            db.commit()
            db.refresh(admin_user)

            print("Admin account created successfully.")
            print("Admin User ID:", admin_user.id)

finally:
    db.close()
