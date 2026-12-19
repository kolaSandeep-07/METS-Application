from pydantic import BaseModel, EmailStr, Field, model_validator

class UserCreate(BaseModel):
    full_name: str
    email: EmailStr
    password: str
    role: str = "employee"

class UserResponse(BaseModel):
    id: int
    full_name: str
    email: EmailStr
    role: str
    is_active: bool

    class Config:
        from_attributes = True

from typing import Optional

class LoginRequest(BaseModel):
    email: Optional[EmailStr] = None
    identifier: Optional[str] = Field(default=None, min_length=1, max_length=255)
    password: str = Field(min_length=1)

    @model_validator(mode="after")
    def require_login_identifier(self):
        if not self.email and not self.identifier:
            raise ValueError("Provide email or employee ID/mobile number")
        return self