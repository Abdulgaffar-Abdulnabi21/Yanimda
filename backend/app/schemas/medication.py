import uuid
from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class _MedicationValidation(BaseModel):
    @field_validator('name', check_fields=False)
    @classmethod
    def nonblank_name(cls, value):
        if value is not None and not value.strip():
            raise ValueError('İlaç adı boş olamaz.')
        return value.strip() if value is not None else None

    @field_validator('dosage', check_fields=False)
    @classmethod
    def nonblank_dose(cls, value):
        if value is not None and not value.strip():
            raise ValueError('Doz bilgisi boş olamaz.')
        return value.strip() if value is not None else None

    @model_validator(mode='after')
    def date_order(self):
        if self.start_date and self.end_date and self.end_date < self.start_date:
            raise ValueError('Bitiş tarihi başlangıçtan önce olamaz.')
        return self


class MedicationCreate(_MedicationValidation):
    name: str = Field(min_length=2, max_length=120)
    dosage: str = Field(min_length=2, max_length=100)
    instructions: str | None = Field(default=None, max_length=255)
    start_date: date
    end_date: date | None = None


class MedicationUpdate(_MedicationValidation):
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