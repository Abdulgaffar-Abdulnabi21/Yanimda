import uuid
from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field


class ProfileUpdate(BaseModel):
    birth_date: date | None = None
    phone: str | None = Field(
        default=None,
        max_length=20,
    )


class ProfileRead(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    birth_date: date | None
    phone: str | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)