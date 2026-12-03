"""Account-scoped caregiver access. No remote push or automatic emergency dispatch."""
import hashlib
import secrets
from datetime import datetime, timedelta, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.care import CareCheckin, CareHelpRequest, CareInvitation, CareLink
from app.models.user import User
from app.schemas.care import (
    CareLinkRead, CarePermissions, CheckinCreate, CheckinRead,
    HelpRequestCreate, HelpRequestRead, HelpRequestUpdate, InvitationAccept,
    InvitationCreate, InvitationIssued, InvitationRead,
)

router = APIRouter(prefix='/care', tags=['Care & Safety'])


def _now():
    return datetime.now(timezone.utc)


def _digest(code: str):
    return hashlib.sha256(code.strip().encode('utf-8')).hexdigest()


def _permissions(raw: dict) -> CarePermissions:
    return CarePermissions.model_validate(raw)


def _link_read(link: CareLink, patient: User, caregiver: User) -> CareLinkRead:
    return CareLinkRead(
        id=link.id, patient_id=link.patient_id, patient_name=patient.full_name,
        caregiver_id=link.caregiver_id, caregiver_name=caregiver.full_name,
        permissions=_permissions(link.permissions), created_at=link.created_at,
    )


def _find_link(db: Session, patient_id: UUID, caregiver_id: UUID) -> CareLink:
    link = db.scalar(select(CareLink).where(
        CareLink.patient_id == patient_id, CareLink.caregiver_id == caregiver_id
    ))
    if link is None:
        raise HTTPException(status_code=404, detail='Yakın bağlantısı bulunamadı.')
    return link


@router.post('/invitations', response_model=InvitationIssued, status_code=201)
def invite(payload: InvitationCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    active_count = db.scalar(select(func.count(CareInvitation.id)).where(
        CareInvitation.patient_id == user.id, CareInvitation.used_at.is_(None),
        CareInvitation.revoked_at.is_(None), CareInvitation.expires_at > _now(),
    )) or 0
    if active_count >= 5:
        raise HTTPException(status_code=429, detail='En fazla 5 aktif davet oluşturabilirsiniz.')
    code = secrets.token_urlsafe(24)
    invitation = CareInvitation(
        patient_id=user.id, token_hash=_digest(code),
        permissions=payload.permissions.model_dump(), expires_at=_now() + timedelta(hours=24),
    )
    db.add(invitation)
    db.commit()
    db.refresh(invitation)
    return InvitationIssued.model_validate({
        'id': invitation.id, 'expires_at': invitation.expires_at,
        'created_at': invitation.created_at, 'used_at': invitation.used_at,
        'revoked_at': invitation.revoked_at, 'permissions': invitation.permissions, 'code': code,
    })


@router.get('/invitations', response_model=list[InvitationRead])
def invitations(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return db.scalars(select(CareInvitation).where(
        CareInvitation.patient_id == user.id
    ).order_by(CareInvitation.created_at.desc()).limit(30)).all()


@router.delete('/invitations/{invitation_id}', status_code=204)
def revoke_invitation(invitation_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    invitation = db.scalar(select(CareInvitation).where(
        CareInvitation.id == invitation_id, CareInvitation.patient_id == user.id
    ))
    if invitation is None:
        raise HTTPException(status_code=404, detail='Davet bulunamadı.')
    invitation.revoked_at = _now()
    db.commit()
    return Response(status_code=204)


@router.post('/invitations/accept', response_model=CareLinkRead, status_code=201)
def accept_invitation(payload: InvitationAccept, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    # Lock invite to prevent the same code being used by two accounts at once.
    invite_row = db.scalar(select(CareInvitation).where(
        CareInvitation.token_hash == _digest(payload.code)
    ).with_for_update())
    if (invite_row is None or invite_row.revoked_at is not None or
        invite_row.used_at is not None or invite_row.expires_at <= _now()):
        raise HTTPException(status_code=400, detail='Davet kodu geçersiz, kullanılmış veya süresi dolmuş.')
    if invite_row.patient_id == user.id:
        raise HTTPException(status_code=400, detail='Kendi davetinizi kabul edemezsiniz.')
    patient = db.get(User, invite_row.patient_id)
    if patient is None or not patient.is_active:
        raise HTTPException(status_code=400, detail='Davet sahibi aktif değil.')
    existing = db.scalar(select(CareLink).where(
        CareLink.patient_id == patient.id, CareLink.caregiver_id == user.id
    ))
    if existing is not None:
        raise HTTPException(status_code=409, detail='Bu kullanıcıyla zaten bağlantınız var.')
    link = CareLink(patient_id=patient.id, caregiver_id=user.id, permissions=invite_row.permissions)
    invite_row.used_at = _now()
    db.add(link)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail='Bağlantı oluşturulamadı; tekrar kontrol edin.')
    db.refresh(link)
    return _link_read(link, patient, user)


@router.get('/links', response_model=list[CareLinkRead])
def my_links(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    result = []
    for link, caregiver in db.execute(
        select(CareLink, User).join(User, User.id == CareLink.caregiver_id)
        .where(CareLink.patient_id == user.id).order_by(CareLink.created_at.desc())
    ).all():
        result.append(_link_read(link, user, caregiver))
    return result


@router.get('/assigned', response_model=list[CareLinkRead])
def assigned(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    result = []
    for link, patient in db.execute(
        select(CareLink, User).join(User, User.id == CareLink.patient_id)
        .where(CareLink.caregiver_id == user.id).order_by(CareLink.created_at.desc())
    ).all():
        result.append(_link_read(link, patient, user))
    return result


@router.put('/links/{link_id}/permissions', response_model=CareLinkRead)
def update_permissions(link_id: UUID, payload: CarePermissions, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    link = db.scalar(select(CareLink).where(CareLink.id == link_id, CareLink.patient_id == user.id))
    if link is None:
        raise HTTPException(status_code=404, detail='Bağlantı bulunamadı.')
    link.permissions = payload.model_dump()
    db.commit()
    db.refresh(link)
    return _link_read(link, user, db.get(User, link.caregiver_id))


@router.delete('/links/{link_id}', status_code=204)
def unlink(link_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    link = db.scalar(select(CareLink).where(CareLink.id == link_id))
    if link is None or user.id not in (link.patient_id, link.caregiver_id):
        raise HTTPException(status_code=404, detail='Bağlantı bulunamadı.')
    db.delete(link)
    db.commit()
    return Response(status_code=204)


@router.post('/checkins', response_model=CheckinRead, status_code=201)
def checkin(payload: CheckinCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    row = CareCheckin(patient_id=user.id, **payload.model_dump())
    db.add(row)
    # A request appears in linked caregiver's dashboard, but does NOT send push.
    if payload.status == 'need_help':
        db.add(CareHelpRequest(patient_id=user.id, kind='help', note=payload.note))
    db.commit()
    db.refresh(row)
    return row


@router.get('/checkins', response_model=list[CheckinRead])
def own_checkins(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return db.scalars(select(CareCheckin).where(CareCheckin.patient_id == user.id)
                      .order_by(CareCheckin.created_at.desc()).limit(30)).all()


@router.get('/assigned/{patient_id}/checkins', response_model=list[CheckinRead])
def patient_checkins(patient_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    link = _find_link(db, patient_id, user.id)
    if not _permissions(link.permissions).checkins:
        raise HTTPException(status_code=403, detail='Durum kayıtlarını görme izniniz yok.')
    return db.scalars(select(CareCheckin).where(CareCheckin.patient_id == patient_id)
                      .order_by(CareCheckin.created_at.desc()).limit(30)).all()


@router.post('/requests', response_model=HelpRequestRead, status_code=201)
def create_request(payload: HelpRequestCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    row = CareHelpRequest(patient_id=user.id, **payload.model_dump())
    db.add(row)
    db.commit()
    db.refresh(row)
    return row


@router.get('/requests', response_model=list[HelpRequestRead])
def own_requests(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return db.scalars(select(CareHelpRequest).where(CareHelpRequest.patient_id == user.id)
                      .order_by(CareHelpRequest.created_at.desc()).limit(50)).all()


@router.get('/assigned/{patient_id}/requests', response_model=list[HelpRequestRead])
def caregiver_requests(patient_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    _find_link(db, patient_id, user.id)
    return db.scalars(select(CareHelpRequest).where(CareHelpRequest.patient_id == patient_id)
                      .order_by(CareHelpRequest.created_at.desc()).limit(50)).all()


@router.patch('/assigned/{patient_id}/requests/{request_id}', response_model=HelpRequestRead)
def caregiver_request_action(patient_id: UUID, request_id: UUID, payload: HelpRequestUpdate,
                             db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    _find_link(db, patient_id, user.id)
    row = db.scalar(select(CareHelpRequest).where(CareHelpRequest.id == request_id,
                                                 CareHelpRequest.patient_id == patient_id).with_for_update())
    if row is None:
        raise HTTPException(status_code=404, detail='Yardım isteği bulunamadı.')
    if row.status == 'resolved':
        raise HTTPException(status_code=409, detail='İstek zaten kapatılmış.')
    if payload.status == 'acknowledged' and row.status == 'acknowledged' and row.acknowledged_by != user.id:
        raise HTTPException(status_code=409, detail='Talep başka bir yakın tarafından üstlenilmiş.')
    if row.status == 'open':
        row.acknowledged_by = user.id
    elif row.acknowledged_by != user.id:
        raise HTTPException(status_code=403, detail='Talebi üstlenen yakın değiştirebilir.')
    row.status = payload.status
    db.commit()
    db.refresh(row)
    return row


@router.patch('/requests/{request_id}', response_model=HelpRequestRead)
def patient_request_action(request_id: UUID, payload: HelpRequestUpdate,
                           db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    if payload.status != 'resolved':
        raise HTTPException(status_code=400, detail='Kullanıcı yalnızca kendi isteğini kapatabilir.')
    row = db.scalar(select(CareHelpRequest).where(CareHelpRequest.id == request_id,
                                                 CareHelpRequest.patient_id == user.id))
    if row is None:
        raise HTTPException(status_code=404, detail='Yardım isteği bulunamadı.')
    row.status = 'resolved'
    db.commit()
    db.refresh(row)
    return row
