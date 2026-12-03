"""Explicit response model prevents unplanned exposure of model fields."""
from datetime import date, datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel, Field

from app.schemas.care import CarePermissions


class CareDashboardRead(BaseModel):
    patient_id: UUID
    patient_name: str
    as_of: datetime
    day: date
    permissions: CarePermissions
    checkin: dict[str, Any] | None = None
    requests: list[dict[str, Any]] = Field(default_factory=list)
    medications: list[dict[str, Any]] | None = None
    tasks: list[dict[str, Any]] | None = None
    appointments: list[dict[str, Any]] | None = None
    water: dict[str, Any] | None = None
    wellness: dict[str, Any] | None = None
    measurements: list[dict[str, Any]] | None = None
