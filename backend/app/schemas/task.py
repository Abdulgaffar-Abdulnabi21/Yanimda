from datetime import date, datetime, time
from uuid import UUID

from pydantic import BaseModel, Field


class TaskCreate(BaseModel):
    title: str = Field(min_length=1, max_length=150)
    description: str | None = None
    time_of_day: time | None = None
    start_date: date | None = None
    end_date: date | None = None
    days_of_week: list[int] | None = None


class TaskUpdate(BaseModel):
    title: str = Field(min_length=1, max_length=150)
    description: str | None = None
    time_of_day: time | None = None
    start_date: date | None = None
    end_date: date | None = None
    days_of_week: list[int] | None = None
    is_active: bool = True


class TaskResponse(BaseModel):
    id: UUID
    user_id: UUID
    title: str
    description: str | None
    time_of_day: time | None
    start_date: date | None
    end_date: date | None
    days_of_week: list[int] | None
    is_active: bool
    created_at: datetime
    updated_at: datetime

    model_config = {
        "from_attributes": True,
    }


class TaskActionRequest(BaseModel):
    status: str
    note: str | None = None


class TodayTaskResponse(BaseModel):
    task_id: UUID
    title: str
    description: str | None
    time_of_day: time | None
    log_id: UUID | None
    status: str
    action_at: datetime | None
    note: str | None