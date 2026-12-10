import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class MedicationLogCreate(BaseModel):
    schedule_id: uuid.UUID
    scheduled_for: datetime


class MedicationLogStatusUpdate(BaseModel):
    status: Literal["taken", "skipped", "pending"]
    note: str | None = Field(
        default=None,
        max_length=255,
    )


class MedicationLogRead(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    medication_id: uuid.UUID
    schedule_id: uuid.UUID
    scheduled_for: datetime
    status: str
    action_at: datetime | None
    note: str | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)