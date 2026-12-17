from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator


class RetailerCreate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    shop_name: str = Field(min_length=2, max_length=150)
    owner_name: str = Field(min_length=2, max_length=100)
    phone: str = Field(pattern=r"^\+?[0-9]{10,15}$")
    email: Optional[EmailStr] = None
    address: Optional[str] = Field(default=None, max_length=255)
    city: Optional[str] = Field(default=None, max_length=100)
    gst_number: Optional[str] = Field(default=None, min_length=15, max_length=15)


class RetailerUpdate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    shop_name: Optional[str] = Field(default=None, min_length=2, max_length=150)
    owner_name: Optional[str] = Field(default=None, min_length=2, max_length=100)
    phone: Optional[str] = Field(default=None, pattern=r"^\+?[0-9]{10,15}$")
    email: Optional[EmailStr] = None
    address: Optional[str] = Field(default=None, max_length=255)
    city: Optional[str] = Field(default=None, max_length=100)
    gst_number: Optional[str] = Field(default=None, min_length=15, max_length=15)
    is_active: Optional[bool] = None

    @field_validator("shop_name", "owner_name", "phone", "is_active")
    @classmethod
    def not_null(cls, value):
        if value is None:
            raise ValueError("This field cannot be null")
        return value


class RetailerResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    shop_name: str
    owner_name: str
    phone: str
    email: Optional[str]
    address: Optional[str]
    city: Optional[str]
    gst_number: Optional[str]
    is_active: bool
    created_by: int
    created_at: datetime
    updated_at: datetime


class RetailerList(BaseModel):
    total: int
    items: list[RetailerResponse]