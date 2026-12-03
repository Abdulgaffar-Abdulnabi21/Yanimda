import uuid

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.medication import Medication
from app.models.medication_schedule import MedicationSchedule
from app.models.user import User
from app.schemas.medication_schedule import (
    MedicationScheduleCreate,
    MedicationScheduleRead,
    MedicationScheduleUpdate,
)


router = APIRouter(
    prefix="/medications",
    tags=["Medication Schedules"],
)


def get_owned_medication(
    medication_id: uuid.UUID,
    current_user: User,
    db: Session,
) -> Medication:
    medication = db.scalar(
        select(Medication).where(
            Medication.id == medication_id,
            Medication.user_id == current_user.id,
        )
    )

    if medication is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="İlaç bulunamadı.",
        )

    return medication


def get_owned_schedule(
    schedule_id: uuid.UUID,
    current_user: User,
    db: Session,
) -> MedicationSchedule:
    schedule = db.scalar(
        select(MedicationSchedule)
        .join(
            Medication,
            Medication.id == MedicationSchedule.medication_id,
        )
        .where(
            MedicationSchedule.id == schedule_id,
            Medication.user_id == current_user.id,
        )
    )

    if schedule is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="İlaç programı bulunamadı.",
        )

    return schedule


@router.post(
    "/{medication_id}/schedules",
    response_model=MedicationScheduleRead,
    status_code=status.HTTP_201_CREATED,
)
def create_schedule(
    medication_id: uuid.UUID,
    schedule_data: MedicationScheduleCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    medication = get_owned_medication(
        medication_id,
        current_user,
        db,
    )

    if not medication.is_active:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Pasif bir ilaca program eklenemez.",
        )

    schedule = MedicationSchedule(
        medication_id=medication.id,
        time_of_day=schedule_data.time_of_day,
        days_of_week=schedule_data.days_of_week,
    )

    db.add(schedule)
    db.commit()
    db.refresh(schedule)

    return schedule


@router.get(
    "/{medication_id}/schedules",
    response_model=list[MedicationScheduleRead],
)
def get_schedules(
    medication_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    medication = get_owned_medication(
        medication_id,
        current_user,
        db,
    )

    schedules = db.scalars(
        select(MedicationSchedule)
        .where(
            MedicationSchedule.medication_id == medication.id
        )
        .order_by(MedicationSchedule.time_of_day)
    ).all()

    return schedules


@router.put(
    "/schedules/{schedule_id}",
    response_model=MedicationScheduleRead,
)
def update_schedule(
    schedule_id: uuid.UUID,
    schedule_data: MedicationScheduleUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    schedule = get_owned_schedule(
        schedule_id,
        current_user,
        db,
    )

    update_data = schedule_data.model_dump(
        exclude_unset=True
    )

    for field, value in update_data.items():
        setattr(schedule, field, value)

    db.commit()
    db.refresh(schedule)

    return schedule


@router.delete(
    "/schedules/{schedule_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
def delete_schedule(
    schedule_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    schedule = get_owned_schedule(
        schedule_id,
        current_user,
        db,
    )

    schedule.is_active = False

    db.commit()

    return Response(
        status_code=status.HTTP_204_NO_CONTENT
    )