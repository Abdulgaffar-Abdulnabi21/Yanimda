import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class AppointmentCreate(BaseModel):
    title: str = Field(
        min_length=1,
        max_length=150,
    )

    hospital_name: str | None = Field(
        default=None,
        max_length=150,
    )

    department: str | None = Field(
        default=None,
        max_length=100,
    )

    doctor_name: str | None = Field(
        default=None,
        max_length=150,
    )

    appointment_at: datetime

    address: str | None = Field(
        default=None,
        max_length=255,
    )

    notes: str | None = Field(
        default=None,
        max_length=500,
    )

    reminder_minutes_before: int | None = Field(
        default=60,
        ge=0,
    )


class AppointmentUpdate(BaseModel):
    title: str | None = Field(
        default=None,
        min_length=1,
        max_length=150,
    )

    hospital_name: str | None = Field(
        default=None,
        max_length=150,
    )

    department: str | None = Field(
        default=None,
        max_length=100,
    )

    doctor_name: str | None = Field(
        default=None,
        max_length=150,
    )

    appointment_at: datetime | None = None

    address: str | None = Field(
        default=None,
        max_length=255,
    )

    notes: str | None = Field(
        default=None,
        max_length=500,
    )

    reminder_minutes_before: int | None = Field(
        default=None,
        ge=0,
    )

    status: Literal[
        "scheduled",
        "completed",
        "not_attended",
        "cancelled",
    ] | None = None


class AppointmentRead(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID

    title: str
    hospital_name: str | None
    department: str | None
    doctor_name: str | None

    appointment_at: datetime

    address: str | None
    notes: str | None

    reminder_minutes_before: int | None
    status: str

    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(
        from_attributes=True
    )