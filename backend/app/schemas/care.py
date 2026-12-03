from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class CarePermissions(BaseModel):
    # Private data starts closed by default; check-ins can be shared by default.
    checkins: bool = True
    medications: bool = False
    appointments: bool = False
    tasks: bool = False
    wellness: bool = False
    measurements: bool = False
    water: bool = False


class InvitationCreate(BaseModel):
    permissions: CarePermissions = Field(default_factory=CarePermissions)


class InvitationRead(BaseModel):
    id: UUID
    expires_at: datetime
    created_at: datetime
    used_at: datetime | None
    revoked_at: datetime | None
    permissions: CarePermissions
    model_config = ConfigDict(from_attributes=True)


class InvitationIssued(InvitationRead):
    code: str


class InvitationAccept(BaseModel):
    code: str = Field(min_length=12, max_length=100)


class CareLinkRead(BaseModel):
    id: UUID
    patient_id: UUID
    patient_name: str
    caregiver_id: UUID
    caregiver_name: str
    permissions: CarePermissions
    created_at: datetime


class CheckinCreate(BaseModel):
    status: Literal['good', 'need_help']
    note: str | None = Field(default=None, max_length=500)


class CheckinRead(BaseModel):
    id: UUID
    patient_id: UUID
    status: str
    note: str | None
    created_at: datetime
    model_config = ConfigDict(from_attributes=True)


class HelpRequestCreate(BaseModel):
    kind: Literal['call_me', 'help', 'sos']
    note: str | None = Field(default=None, max_length=500)


class HelpRequestRead(BaseModel):
    id: UUID
    patient_id: UUID
    kind: str
    note: str | None
    status: str
    acknowledged_by: UUID | None
    created_at: datetime
    updated_at: datetime
    model_config = ConfigDict(from_attributes=True)


class HelpRequestUpdate(BaseModel):
    status: Literal['acknowledged', 'resolved']
