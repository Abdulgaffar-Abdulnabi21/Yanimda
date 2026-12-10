"""Owner-only emergency contacts and local check-in reminder preference API."""
from datetime import time
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.user import User
from app.models.care_safety import CareCheckinSetting, CareEmergencyContact
from app.schemas.care_safety import (
    CheckinSettingRead, CheckinSettingWrite,
    EmergencyContactRead, EmergencyContactWrite,
)

router = APIRouter(prefix='/care/safety', tags=['Care & Safety'])


def _own_contact(db: Session, owner_id: UUID, contact_id: UUID) -> CareEmergencyContact:
    contact = db.scalar(select(CareEmergencyContact).where(
        CareEmergencyContact.id == contact_id,
        CareEmergencyContact.user_id == owner_id,
    ))
    if contact is None:
        raise HTTPException(status_code=404, detail='Acil durum kişisi bulunamadı.')
    return contact


def _clear_primary(db: Session, owner_id: UUID) -> None:
    db.execute(update(CareEmergencyContact).where(
        CareEmergencyContact.user_id == owner_id,
        CareEmergencyContact.is_primary.is_(True),
    ).values(is_primary=False))
    db.flush()


def _next_contact(db: Session, owner_id: UUID, excluded_id: UUID) -> CareEmergencyContact | None:
    """Pick a stable fallback after a primary contact is removed or demoted."""
    return db.scalar(
        select(CareEmergencyContact)
        .where(
            CareEmergencyContact.user_id == owner_id,
            CareEmergencyContact.id != excluded_id,
        )
        .order_by(
            CareEmergencyContact.priority,
            CareEmergencyContact.created_at,
            CareEmergencyContact.id,
        )
        .limit(1)
    )


@router.get('/contacts', response_model=list[EmergencyContactRead])
def list_contacts(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return db.scalars(select(CareEmergencyContact).where(
        CareEmergencyContact.user_id == user.id,
    ).order_by(CareEmergencyContact.is_primary.desc(), CareEmergencyContact.priority,
               CareEmergencyContact.created_at)).all()


@router.post('/contacts', response_model=EmergencyContactRead, status_code=status.HTTP_201_CREATED)
def add_contact(payload: EmergencyContactWrite,
                db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    count = db.scalar(select(func.count(CareEmergencyContact.id)).where(
        CareEmergencyContact.user_id == user.id,
    )) or 0
    if count >= 5:
        raise HTTPException(status_code=400, detail='En fazla 5 acil durum kişisi eklenebilir.')
    make_primary = payload.is_primary or count == 0
    if make_primary:
        _clear_primary(db, user.id)
    row = CareEmergencyContact(
        user_id=user.id, name=payload.name, phone=payload.phone,
        relation=payload.relation, is_primary=make_primary, priority=count + 1,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return row


@router.put('/contacts/{contact_id}', response_model=EmergencyContactRead)
def edit_contact(contact_id: UUID, payload: EmergencyContactWrite,
                 db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    row = _own_contact(db, user.id, contact_id)
    was_primary = row.is_primary
    if payload.is_primary:
        _clear_primary(db, user.id)
    row.name = payload.name
    row.relation = payload.relation
    row.phone = payload.phone
    row.is_primary = payload.is_primary
    if was_primary and not payload.is_primary:
        db.flush()
        replacement = _next_contact(db, user.id, row.id)
        if replacement is None:
            # Keep the only contact primary, rather than leaving none.
            row.is_primary = True
        else:
            replacement.is_primary = True
    db.commit()
    db.refresh(row)
    return row


@router.delete('/contacts/{contact_id}', status_code=status.HTTP_204_NO_CONTENT)
def delete_contact(contact_id: UUID, db: Session = Depends(get_db),
                   user: User = Depends(get_current_user)):
    row = _own_contact(db, user.id, contact_id)
    was_primary = row.is_primary
    db.delete(row)
    if was_primary:
        db.flush()
        replacement = _next_contact(db, user.id, row.id)
        if replacement is not None:
            replacement.is_primary = True
    db.commit()
    return Response(status_code=204)


@router.get('/settings', response_model=CheckinSettingRead)
def get_settings(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    row = db.get(CareCheckinSetting, user.id)
    if row is None:
        return CheckinSettingRead(reminder_enabled=False, reminder_time=time(20, 0))
    return row


@router.put('/settings', response_model=CheckinSettingRead)
def save_settings(payload: CheckinSettingWrite,
                  db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    row = db.get(CareCheckinSetting, user.id)
    if row is None:
        row = CareCheckinSetting(user_id=user.id)
        db.add(row)
    row.reminder_enabled = payload.reminder_enabled
    row.reminder_time = payload.reminder_time
    db.commit()
    db.refresh(row)
    return row
