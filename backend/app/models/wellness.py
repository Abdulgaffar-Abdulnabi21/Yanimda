import uuid
from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Integer, Numeric, String, Text, Index
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column
from sqlalchemy.sql import func

from app.db.base import Base


class _OwnedWellnessMixin:
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey('users.id', ondelete='CASCADE'), nullable=False
    )
    recorded_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )


class MealEntry(_OwnedWellnessMixin, Base):
    __tablename__ = 'meal_entries'
    __table_args__ = (Index('ix_meal_entries_user_recorded', 'user_id', 'recorded_at'),)

    meal_type: Mapped[str] = mapped_column(String(20), nullable=False)
    description: Mapped[str] = mapped_column(String(500), nullable=False)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)


class ActivityEntry(_OwnedWellnessMixin, Base):
    __tablename__ = 'activity_entries'
    __table_args__ = (Index('ix_activity_entries_user_recorded', 'user_id', 'recorded_at'),)

    activity_type: Mapped[str] = mapped_column(String(40), nullable=False)
    duration_minutes: Mapped[int] = mapped_column(Integer, nullable=False)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)


class WellnessJournal(_OwnedWellnessMixin, Base):
    __tablename__ = 'wellness_journals'
    __table_args__ = (Index('ix_wellness_journals_user_recorded', 'user_id', 'recorded_at'),)

    mood: Mapped[str] = mapped_column(String(20), nullable=False)
    note: Mapped[str] = mapped_column(Text, nullable=False)


class VitalRecord(_OwnedWellnessMixin, Base):
    __tablename__ = 'vital_records'
    __table_args__ = (Index('ix_vital_records_user_recorded', 'user_id', 'recorded_at'),)

    systolic: Mapped[int | None] = mapped_column(Integer, nullable=True)
    diastolic: Mapped[int | None] = mapped_column(Integer, nullable=True)
    pulse: Mapped[int | None] = mapped_column(Integer, nullable=True)
    weight_kg: Mapped[float | None] = mapped_column(Numeric(5, 2), nullable=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
