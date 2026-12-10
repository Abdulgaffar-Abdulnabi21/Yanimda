import uuid

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.medication import Medication
from app.models.user import User
from app.schemas.medication import (
    MedicationCreate,
    MedicationRead,
    MedicationUpdate,
)


router = APIRouter(
    prefix="/medications",
    tags=["Medications"],
)


@router.post(
    "",
    response_model=MedicationRead,
    status_code=status.HTTP_201_CREATED,
)
def create_medication(
    medication_data: MedicationCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    medication = Medication(
        user_id=current_user.id,
        name=medication_data.name.strip(),
        dosage=medication_data.dosage,
        instructions=medication_data.instructions,
        start_date=medication_data.start_date,
        end_date=medication_data.end_date,
    )

    db.add(medication)
    db.commit()
    db.refresh(medication)

    return medication


@router.get("", response_model=list[MedicationRead])
def get_medications(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    medications = db.scalars(
        select(Medication)
        .where(Medication.user_id == current_user.id)
        .order_by(Medication.created_at.desc())
    ).all()

    return medications


@router.get("/{medication_id}", response_model=MedicationRead)
def get_medication(
    medication_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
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


@router.put("/{medication_id}", response_model=MedicationRead)
def update_medication(
    medication_id: uuid.UUID,
    medication_data: MedicationUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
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

    update_data = medication_data.model_dump(
        exclude_unset=True
    )

    for field, value in update_data.items():
        setattr(medication, field, value)

    if medication.name is None or len(medication.name.strip()) < 2:
        raise HTTPException(status_code=422,detail='İlaç adı en az iki karakter olmalı.')
    if medication.dosage is None or len(medication.dosage.strip()) < 2:
        raise HTTPException(status_code=422,detail='Doz bilgisi en az iki karakter olmalı.')
    if medication.start_date is None:
        raise HTTPException(status_code=422,detail='Başlangıç tarihi zorunludur.')
    if medication.start_date and medication.end_date and medication.end_date < medication.start_date:
        raise HTTPException(status_code=422,detail='Bitiş tarihi başlangıçtan önce olamaz.')
    db.commit()
    db.refresh(medication)

    return medication


@router.delete(
    "/{medication_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
def delete_medication(
    medication_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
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

    medication.is_active = False

    db.commit()

    return Response(status_code=status.HTTP_204_NO_CONTENT)