import uuid
from datetime import datetime, timezone
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator


class _EntryBase(BaseModel):
    recorded_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))

    @model_validator(mode='after')
    def validate_recorded_at(self):
        if self.recorded_at.tzinfo is None or self.recorded_at.utcoffset() is None:
            raise ValueError('recorded_at must include a timezone offset')
        return self


class _EntryResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    recorded_at: datetime
    created_at: datetime


class MealInput(_EntryBase):
    meal_type: Literal['breakfast', 'lunch', 'dinner', 'snack']
    description: str = Field(min_length=1, max_length=500)
    note: str | None = Field(default=None, max_length=2000)


class MealOutput(_EntryResponse):
    meal_type: str
    description: str
    note: str | None


class ActivityInput(_EntryBase):
    activity_type: Literal['walking', 'exercise', 'stretching', 'other']
    duration_minutes: int = Field(ge=1, le=1440)
    note: str | None = Field(default=None, max_length=2000)


class ActivityOutput(_EntryResponse):
    activity_type: str
    duration_minutes: int
    note: str | None


class JournalInput(_EntryBase):
    mood: Literal['good', 'neutral', 'low']
    note: str = Field(min_length=1, max_length=4000)


class JournalOutput(_EntryResponse):
    mood: str
    note: str


class VitalInput(_EntryBase):
    systolic: int | None = Field(default=None, ge=1, le=400)
    diastolic: int | None = Field(default=None, ge=1, le=300)
    pulse: int | None = Field(default=None, ge=1, le=300)
    weight_kg: float | None = Field(default=None, gt=0, le=500)
    note: str | None = Field(default=None, max_length=2000)

    @model_validator(mode='after')
    def validate_values(self):
        if (self.systolic is None) != (self.diastolic is None):
            raise ValueError('Systolic and diastolic values must be recorded together')
        if all(v is None for v in (self.systolic, self.diastolic, self.pulse, self.weight_kg)):
            raise ValueError('At least one measurement value is required')
        return self


class VitalOutput(_EntryResponse):
    systolic: int | None
    diastolic: int | None
    pulse: int | None
    weight_kg: float | None
    note: str | None


class WellnessDayResponse(BaseModel):
    date: str
    meals: list[MealOutput]
    activities: list[ActivityOutput]
    journals: list[JournalOutput]
    vitals: list[VitalOutput]
    activity_total_minutes: int


class WellnessHistoryDay(BaseModel):
    date: str
    meal_count: int
    activity_count: int
    activity_total_minutes: int
    journal_count: int
    vital_count: int


class WellnessHistoryResponse(BaseModel):
    start_date: str
    end_date: str
    days: list[WellnessHistoryDay]
