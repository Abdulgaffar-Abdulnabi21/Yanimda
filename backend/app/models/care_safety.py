"""Emergency contact book and per-account check-in reminder preferences.

The records are private to the authenticated owner. This does NOT contact
emergency services or send push notifications to linked caregivers.
"""
import uuid
from datetime import datetime, time

from sqlalchemy import Boolean, DateTime, ForeignKey, Index, Integer, String, Time, func, text
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


class CareEmergencyContact(Base):
    __tablename__ = 'care_emergency_contacts'
    __table_args__ = (
        Index('ix_care_contacts_owner_priority', 'user_id', 'priority'),
        Index('uq_care_contacts_one_primary', 'user_id', unique=True,
              postgresql_where=text('is_primary')),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey('users.id', ondelete='CASCADE'), nullable=False)
    name: Mapped[str] = mapped_column(String(100), nullable=False)
    relation: Mapped[str | None] = mapped_column(String(50), nullable=True)
    phone: Mapped[str] = mapped_column(String(16), nullable=False)
    is_primary: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False, server_default=text('false'))
    priority: Mapped[int] = mapped_column(Integer, nullable=False, default=1, server_default=text('1'))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now(), nullable=False)


class CareCheckinSetting(Base):
    __tablename__ = 'care_checkin_settings'

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    reminder_enabled: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False, server_default=text('false'))
    reminder_time: Mapped[time] = mapped_column(Time(timezone=False), nullable=False, default=time(20, 0), server_default=text("'20:00:00'"))
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now(), nullable=False)
