import uuid
from datetime import datetime, timezone

from fastapi import (
    APIRouter,
    Depends,
    HTTPException,
    Response,
    status,
)
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.appointment import Appointment
from app.models.user import User
from app.schemas.appointment import (
    AppointmentCreate,
    AppointmentRead,
    AppointmentUpdate,
)


router = APIRouter(
    prefix="/appointments",
    tags=["Appointments"],
)


def get_owned_appointment(
    appointment_id: uuid.UUID,
    current_user: User,
    db: Session,
) -> Appointment:
    appointment = db.scalar(
        select(Appointment).where(
            Appointment.id == appointment_id,
            Appointment.user_id == current_user.id,
        )
    )

    if appointment is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Randevu bulunamadı.",
        )

    return appointment


@router.post(
    "",
    response_model=AppointmentRead,
    status_code=status.HTTP_201_CREATED,
)
def create_appointment(
    appointment_data: AppointmentCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    appointment = Appointment(
        user_id=current_user.id,
        title=appointment_data.title.strip(),
        hospital_name=appointment_data.hospital_name,
        department=appointment_data.department,
        doctor_name=appointment_data.doctor_name,
        appointment_at=appointment_data.appointment_at,
        address=appointment_data.address,
        notes=appointment_data.notes,
        reminder_minutes_before=(
            appointment_data.reminder_minutes_before
        ),
        status="scheduled",
    )

    db.add(appointment)
    db.commit()
    db.refresh(appointment)

    return appointment


@router.get(
    "",
    response_model=list[AppointmentRead],
)
def get_appointments(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    appointments = db.scalars(
        select(Appointment)
        .where(
            Appointment.user_id == current_user.id
        )
        .order_by(Appointment.appointment_at.asc())
    ).all()

    return appointments


@router.get(
    "/{appointment_id}",
    response_model=AppointmentRead,
)
def get_appointment(
    appointment_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return get_owned_appointment(
        appointment_id,
        current_user,
        db,
    )


@router.put(
    "/{appointment_id}",
    response_model=AppointmentRead,
)
def update_appointment(
    appointment_id: uuid.UUID,
    appointment_data: AppointmentUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    appointment = get_owned_appointment(
        appointment_id,
        current_user,
        db,
    )

    update_data = appointment_data.model_dump(
        exclude_unset=True
    )

    if 'status' in update_data:
        new_status = update_data['status']
        effective_at = update_data.get('appointment_at') or appointment.appointment_at
        if new_status in ('completed', 'not_attended') and effective_at > datetime.now(timezone.utc):
            raise HTTPException(status_code=422,detail='Gelecek randevuya katılım durumu verilemez.')
    for field, value in update_data.items():
        setattr(
            appointment,
            field,
            value,
        )

    db.commit()
    db.refresh(appointment)

    return appointment


@router.delete(
    "/{appointment_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
def cancel_appointment(
    appointment_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    appointment = get_owned_appointment(
        appointment_id,
        current_user,
        db,
    )

    appointment.status = "cancelled"

    db.commit()

    return Response(
        status_code=status.HTTP_204_NO_CONTENT
    )