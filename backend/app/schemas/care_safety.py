"""Validated, explicit public schemas for safety-related preferences."""
from datetime import datetime, time
from uuid import UUID
import re

from pydantic import BaseModel, ConfigDict, Field, field_validator


class EmergencyContactWrite(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    relation: str | None = Field(default=None, max_length=50)
    phone: str = Field(min_length=7, max_length=30)
    is_primary: bool = False

    @field_validator('name')
    @classmethod
    def valid_name(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 2:
            raise ValueError('İsim en az 2 karakter olmalıdır.')
        return cleaned

    @field_validator('phone')
    @classmethod
    def valid_phone(cls, value: str) -> str:
        # Display separators are accepted but never stored or passed to tel: URIs.
        if not re.fullmatch(r'[+0-9 ()-]+', value.strip()):
            raise ValueError('Telefon numarası geçersiz.')
        raw = re.sub(r'[ ()-]', '', value.strip())
        if not re.fullmatch(r'\+?[0-9]{7,15}', raw):
            raise ValueError('Telefon 7-15 rakam içermelidir.')
        return raw

    @field_validator('relation')
    @classmethod
    def clean_relation(cls, value: str | None) -> str | None:
        return value.strip() or None if value is not None else None


class EmergencyContactRead(BaseModel):
    id: UUID
    user_id: UUID
    name: str
    relation: str | None
    phone: str
    is_primary: bool
    priority: int
    created_at: datetime
    updated_at: datetime
    model_config = ConfigDict(from_attributes=True)


class CheckinSettingWrite(BaseModel):
    reminder_enabled: bool
    reminder_time: time

    @field_validator('reminder_time')
    @classmethod
    def no_timezone(cls, value: time) -> time:
        if value.tzinfo is not None:
            raise ValueError('Yerel saat bilgisi gönderilmelidir.')
        return value.replace(second=0, microsecond=0)


class CheckinSettingRead(BaseModel):
    reminder_enabled: bool
    reminder_time: time
    model_config = ConfigDict(from_attributes=True)
