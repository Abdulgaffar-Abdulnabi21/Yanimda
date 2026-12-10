import uuid
from datetime import date, datetime, time
from typing import Literal

from pydantic import BaseModel, Field

class TodayMedicationItem(BaseModel):
    medication_id: uuid.UUID
    medication_name: str
    dosage: str | None
    instructions: str | None

    schedule_id: uuid.UUID
    time_of_day: time
    scheduled_for: datetime

    log_id: uuid.UUID | None
    status: str
    action_at: datetime | None
    note: str | None


class TodayMedicationResponse(BaseModel):
    date: date
    items: list[TodayMedicationItem]


class TodayMedicationActionRequest(BaseModel):
    status: Literal["taken", "skipped", "pending"]

    target_date: date | None = None

    note: str | None = Field(
        default=None,
        max_length=255,
    )
class TodayAppointmentItem(BaseModel):
    id: uuid.UUID
    title: str

    hospital_name: str | None
    department: str | None
    doctor_name: str | None

    appointment_at: datetime

    address: str | None
    notes: str | None

    reminder_minutes_before: int | None
    status: str


class TodayOverviewResponse(BaseModel):
    date: date
    medications: list[TodayMedicationItem]
    appointments: list[TodayAppointmentItem]