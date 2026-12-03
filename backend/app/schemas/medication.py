import uuid
from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field


class MedicationCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    dosage: str | None = Field(default=None, max_length=100)
    instructions: str | None = Field(default=None, max_length=255)
    start_date: date | None = None
    end_date: date | None = None


class MedicationUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    dosage: str | None = Field(default=None, max_length=100)
    instructions: str | None = Field(default=None, max_length=255)
    start_date: date | None = None
    end_date: date | None = None
    is_active: bool | None = None


class MedicationRead(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    name: str
    dosage: str | None
    instructions: str | None
    start_date: date | None
    end_date: date | None
    is_active: bool
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)