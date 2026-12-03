from datetime import date, datetime
from uuid import UUID

from pydantic import BaseModel, Field


class WaterEntryCreate(BaseModel):
    amount_ml: int = Field(
        ge=50,
        le=1000,
    )


class WaterEntryResponse(BaseModel):
    id: UUID
    user_id: UUID
    amount_ml: int
    logged_at: datetime
    created_at: datetime

    model_config = {
        "from_attributes": True,
    }


class TodayWaterResponse(BaseModel):
    date: date
    total_ml: int
    entries: list[WaterEntryResponse]