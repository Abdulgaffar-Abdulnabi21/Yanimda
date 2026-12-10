import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.medication import Medication
from app.models.medication_log import MedicationLog
from app.models.medication_schedule import MedicationSchedule
from app.models.user import User
from app.schemas.medication_log import (
    MedicationLogCreate,
    MedicationLogRead,
    MedicationLogStatusUpdate,
)


router = APIRouter(
    prefix="/medication-logs",
    tags=["Medication Logs"],
)


def get_owned_schedule(
    schedule_id: uuid.UUID,
    current_user: User,
    db: Session,
) -> tuple[MedicationSchedule, Medication]:
    result = db.execute(
        select(MedicationSchedule, Medication)
        .join(
            Medication,
            Medication.id == MedicationSchedule.medication_id,
        )
        .where(
            MedicationSchedule.id == schedule_id,
            Medication.user_id == current_user.id,
        )
    ).first()

    if result is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="İlaç programı bulunamadı.",
        )

    schedule, medication = result

    return schedule, medication


@router.post(
    "",
    response_model=MedicationLogRead,
    status_code=status.HTTP_201_CREATED,
)
def create_medication_log(
    log_data: MedicationLogCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    schedule, medication = get_owned_schedule(
        log_data.schedule_id,
        current_user,
        db,
    )

    if not medication.is_active or not schedule.is_active:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Pasif ilaç veya program için kayıt oluşturulamaz.",
        )

    log = MedicationLog(
        user_id=current_user.id,
        medication_id=medication.id,
        schedule_id=schedule.id,
        scheduled_for=log_data.scheduled_for,
        status="pending",
    )

    db.add(log)

    try:
        db.commit()
    except IntegrityError:
        db.rollback()

        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Bu doz için zaten bir kayıt bulunuyor.",
        )

    db.refresh(log)

    return log


@router.get(
    "",
    response_model=list[MedicationLogRead],
)
def get_medication_logs(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    logs = db.scalars(
        select(MedicationLog)
        .where(
            MedicationLog.user_id == current_user.id
        )
        .order_by(MedicationLog.scheduled_for.desc())
    ).all()

    return logs


@router.patch(
    "/{log_id}/status",
    response_model=MedicationLogRead,
)
def update_medication_log_status(
    log_id: uuid.UUID,
    log_data: MedicationLogStatusUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    log = db.scalar(
        select(MedicationLog).where(
            MedicationLog.id == log_id,
            MedicationLog.user_id == current_user.id,
        )
    )

    if log is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="İlaç kullanım kaydı bulunamadı.",
        )

    if log.status != 'pending' and log_data.status != 'pending':
        raise HTTPException(status_code=409,detail='Bu doz zaten işaretlendi. Önce geri alın.')
    log.status = log_data.status
    log.note = log_data.note
    log.action_at = None if log_data.status == "pending" else datetime.now(timezone.utc)

    db.commit()
    db.refresh(log)

    return log