import uuid
from datetime import datetime, time

from pydantic import (
    BaseModel,
    ConfigDict,
    field_validator,
    model_validator,
)


class MedicationScheduleCreate(BaseModel):
    time_of_day: time
    days_of_week: list[int] | None = None

    @field_validator("days_of_week")
    @classmethod
    def validate_days(cls, value):
        if value is None:
            return value

        if len(value) == 0:
            raise ValueError(
                "Her gün için days_of_week alanını null bırakın."
            )

        if any(day < 0 or day > 6 for day in value):
            raise ValueError(
                "Haftanın günleri 0 ile 6 arasında olmalıdır."
            )

        return sorted(set(value))


class MedicationScheduleUpdate(BaseModel):
    time_of_day: time | None = None
    days_of_week: list[int] | None = None
    is_active: bool | None = None

    @field_validator("days_of_week")
    @classmethod
    def validate_days(cls, value):
        if value is None:
            return value

        if len(value) == 0:
            raise ValueError(
                "Her gün için days_of_week alanını null bırakın."
            )

        if any(day < 0 or day > 6 for day in value):
            raise ValueError(
                "Haftanın günleri 0 ile 6 arasında olmalıdır."
            )

        return sorted(set(value))

    @model_validator(mode="after")
    def validate_time(self):
        if (
            "time_of_day" in self.model_fields_set
            and self.time_of_day is None
        ):
            raise ValueError(
                "time_of_day null olamaz."
            )

        return self


class MedicationScheduleRead(BaseModel):
    id: uuid.UUID
    medication_id: uuid.UUID
    time_of_day: time
    days_of_week: list[int] | None
    is_active: bool
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)