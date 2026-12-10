import uuid
from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo
from app.models.appointment import Appointment
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.medication import Medication
from app.models.medication_log import MedicationLog
from app.models.medication_schedule import MedicationSchedule
from app.models.user import User
from app.schemas.today import (
    TodayAppointmentItem,
    TodayMedicationActionRequest,
    TodayMedicationItem,
    TodayMedicationResponse,
    TodayOverviewResponse,
)


router = APIRouter(
    prefix="/today",
    tags=["Today"],
)


ISTANBUL_TZ = ZoneInfo("Europe/Istanbul")


@router.get(
    "/medications",
    response_model=TodayMedicationResponse,
)
def get_today_medications(
    target_date: date | None = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if target_date is None:
        target_date = datetime.now(ISTANBUL_TZ).date()

    rows = db.execute(
        select(MedicationSchedule, Medication)
        .join(
            Medication,
            Medication.id == MedicationSchedule.medication_id,
        )
        .where(
            Medication.user_id == current_user.id,
            Medication.is_active.is_(True),
            MedicationSchedule.is_active.is_(True),
        )
        .order_by(MedicationSchedule.time_of_day)
    ).all()

    day_start = datetime.combine(
        target_date,
        time.min,
        tzinfo=ISTANBUL_TZ,
    )

    day_end = day_start + timedelta(days=1)

    logs = db.scalars(
        select(MedicationLog).where(
            MedicationLog.user_id == current_user.id,
            MedicationLog.scheduled_for >= day_start,
            MedicationLog.scheduled_for < day_end,
        )
    ).all()

    log_map = {
        (
            log.schedule_id,
            log.scheduled_for.astimezone(ISTANBUL_TZ).replace(
                second=0,
                microsecond=0,
            ),
        ): log
        for log in logs
    }

    weekday = target_date.weekday()

    items: list[TodayMedicationItem] = []

    for schedule, medication in rows:
        if (
            medication.start_date is not None
            and target_date < medication.start_date
        ):
            continue

        if (
            medication.end_date is not None
            and target_date > medication.end_date
        ):
            continue

        if (
            schedule.days_of_week is not None
            and weekday not in schedule.days_of_week
        ):
            continue

        scheduled_for = datetime.combine(
            target_date,
            schedule.time_of_day,
            tzinfo=ISTANBUL_TZ,
        )

        lookup_key = (
            schedule.id,
            scheduled_for.replace(
                second=0,
                microsecond=0,
            ),
        )

        log = log_map.get(lookup_key)

        items.append(
            TodayMedicationItem(
                medication_id=medication.id,
                medication_name=medication.name,
                dosage=medication.dosage,
                instructions=medication.instructions,
                schedule_id=schedule.id,
                time_of_day=schedule.time_of_day,
                scheduled_for=scheduled_for,
                log_id=log.id if log else None,
                status=log.status if log else "pending",
                action_at=log.action_at if log else None,
                note=log.note if log else None,
            )
        )

    return TodayMedicationResponse(
        date=target_date,
        items=items,
    )

@router.post(
    "/medications/{schedule_id}/action",
    response_model=TodayMedicationItem,
)
def set_today_medication_action(
    schedule_id: uuid.UUID,
    action_data: TodayMedicationActionRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    target_date = action_data.target_date

    if target_date is None:
        target_date = datetime.now(ISTANBUL_TZ).date()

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
            status_code=404,
            detail="İlaç programı bulunamadı.",
        )

    schedule, medication = result

    if not medication.is_active or not schedule.is_active:
        raise HTTPException(
            status_code=400,
            detail="Pasif ilaç veya program üzerinde işlem yapılamaz.",
        )

    if (
        medication.start_date is not None
        and target_date < medication.start_date
    ):
        raise HTTPException(
            status_code=400,
            detail="İlaç bu tarihte henüz başlamamış.",
        )

    if (
        medication.end_date is not None
        and target_date > medication.end_date
    ):
        raise HTTPException(
            status_code=400,
            detail="İlacın kullanım süresi bu tarihte sona ermiş.",
        )

    weekday = target_date.weekday()

    if (
        schedule.days_of_week is not None
        and weekday not in schedule.days_of_week
    ):
        raise HTTPException(
            status_code=400,
            detail="Bu ilaç programı seçilen gün için geçerli değil.",
        )

    scheduled_for = datetime.combine(
        target_date,
        schedule.time_of_day,
        tzinfo=ISTANBUL_TZ,
    )

    log = db.scalar(
        select(MedicationLog).where(
            MedicationLog.user_id == current_user.id,
            MedicationLog.schedule_id == schedule.id,
            MedicationLog.scheduled_for == scheduled_for,
        )
    )

    if log is not None and log.status != 'pending' and action_data.status != 'pending':
        raise HTTPException(status_code=409, detail='Bu doz zaten işaretlendi. Önce geri alın.')

    if log is None and action_data.status == 'pending':
        raise HTTPException(status_code=409, detail='Geri alınacak ilaç kaydı bulunamadı.')

    if log is None:
        log = MedicationLog(
            user_id=current_user.id,
            medication_id=medication.id,
            schedule_id=schedule.id,
            scheduled_for=scheduled_for,
            status=action_data.status,
            action_at=datetime.now(timezone.utc),
            note=action_data.note,
        )

        db.add(log)

    else:
        log.status = action_data.status
        log.action_at = None if action_data.status == "pending" else datetime.now(timezone.utc)
        log.note = action_data.note

    try:
        db.commit()
    except IntegrityError:
        # Concurrent taps can race on the unique (schedule_id, scheduled_for).
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="İlaç kaydı eşzamanlı değişti. Listeyi yenileyip tekrar deneyin.",
        ) from None
    db.refresh(log)

    return TodayMedicationItem(
        medication_id=medication.id,
        medication_name=medication.name,
        dosage=medication.dosage,
        instructions=medication.instructions,
        schedule_id=schedule.id,
        time_of_day=schedule.time_of_day,
        scheduled_for=scheduled_for,
        log_id=log.id,
        status=log.status,
        action_at=log.action_at,
        note=log.note,
    )
@router.get(
    "",
    response_model=TodayOverviewResponse,
)
def get_today_overview(
    target_date: date | None = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if target_date is None:
        target_date = datetime.now(ISTANBUL_TZ).date()

    day_start = datetime.combine(
        target_date,
        time.min,
        tzinfo=ISTANBUL_TZ,
    )

    day_end = day_start + timedelta(days=1)

    medication_rows = db.execute(
        select(MedicationSchedule, Medication)
        .join(
            Medication,
            Medication.id == MedicationSchedule.medication_id,
        )
        .where(
            Medication.user_id == current_user.id,
            Medication.is_active.is_(True),
            MedicationSchedule.is_active.is_(True),
        )
        .order_by(MedicationSchedule.time_of_day)
    ).all()

    logs = db.scalars(
        select(MedicationLog).where(
            MedicationLog.user_id == current_user.id,
            MedicationLog.scheduled_for >= day_start,
            MedicationLog.scheduled_for < day_end,
        )
    ).all()

    log_map = {
        (
            log.schedule_id,
            log.scheduled_for.astimezone(ISTANBUL_TZ).replace(
                second=0,
                microsecond=0,
            ),
        ): log
        for log in logs
    }

    weekday = target_date.weekday()

    medication_items: list[TodayMedicationItem] = []

    for schedule, medication in medication_rows:
        if (
            medication.start_date is not None
            and target_date < medication.start_date
        ):
            continue

        if (
            medication.end_date is not None
            and target_date > medication.end_date
        ):
            continue

        if (
            schedule.days_of_week is not None
            and weekday not in schedule.days_of_week
        ):
            continue

        scheduled_for = datetime.combine(
            target_date,
            schedule.time_of_day,
            tzinfo=ISTANBUL_TZ,
        )

        lookup_key = (
            schedule.id,
            scheduled_for.replace(
                second=0,
                microsecond=0,
            ),
        )

        log = log_map.get(lookup_key)

        medication_items.append(
            TodayMedicationItem(
                medication_id=medication.id,
                medication_name=medication.name,
                dosage=medication.dosage,
                instructions=medication.instructions,
                schedule_id=schedule.id,
                time_of_day=schedule.time_of_day,
                scheduled_for=scheduled_for,
                log_id=log.id if log else None,
                status=log.status if log else "pending",
                action_at=log.action_at if log else None,
                note=log.note if log else None,
            )
        )

    appointments = db.scalars(
        select(Appointment)
        .where(
            Appointment.user_id == current_user.id,
            Appointment.appointment_at >= day_start,
            Appointment.appointment_at < day_end,
        )
        .order_by(Appointment.appointment_at.asc())
    ).all()

    appointment_items = [
        TodayAppointmentItem(
            id=appointment.id,
            title=appointment.title,
            hospital_name=appointment.hospital_name,
            department=appointment.department,
            doctor_name=appointment.doctor_name,
            appointment_at=appointment.appointment_at,
            address=appointment.address,
            notes=appointment.notes,
            reminder_minutes_before=appointment.reminder_minutes_before,
            status=appointment.status,
        )
        for appointment in appointments
    ]

    return TodayOverviewResponse(
        date=target_date,
        medications=medication_items,
        appointments=appointment_items,
    )