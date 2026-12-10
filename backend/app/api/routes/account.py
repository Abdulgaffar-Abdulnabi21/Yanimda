"""Email ownership, credential recovery, password changes and verified deletion."""
import hashlib
import hmac
import secrets
import smtplib
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.login_rate_limit import enforce_login_limit
from app.core.account_email import MailNotConfigured, send_account_code
from app.core.config import settings
from app.core.security import hash_password, verify_password
from app.db.session import get_db
from app.models.account_code import AccountCode
from app.models.user import User

router = APIRouter(prefix='/account',tags=['Account & Security'])
CODE_TTL=timedelta(minutes=15)

class EmailRequest(BaseModel):
    email: EmailStr
class CodeRequest(EmailRequest):
    code: str = Field(pattern=r'^\d{8}$')
class ResetRequest(CodeRequest):
    new_password: str = Field(min_length=8,max_length=128)
class PasswordChange(BaseModel):
    current_password: str
    new_password: str = Field(min_length=8,max_length=128)
class DeleteAccount(BaseModel):
    password: str
    confirmation: str

def _hash(user_id, purpose, code):
    msg=f'{user_id}:{purpose}:{code}'.encode()
    return hmac.new(settings.jwt_secret_key.encode(),msg,hashlib.sha256).hexdigest()

def _send_code(db, user, purpose):
    now=datetime.now(timezone.utc)
    row=db.scalar(select(AccountCode).where(AccountCode.user_id==user.id,AccountCode.purpose==purpose).with_for_update())
    if row is not None and row.sent_at+timedelta(seconds=90)>now:
        # A throttled resend keeps the older, still-valid code intact.
        return
    code=f'{secrets.randbelow(100000000):08d}'
    # Do not invalidate the previous code when email delivery fails.
    try:
        send_account_code(user.email,code,purpose)
    except (MailNotConfigured, smtplib.SMTPException, OSError):
        db.rollback()
        raise HTTPException(status_code=503,detail='E-posta gönderilemedi. Servis ayarlarını kontrol edin.')
    if row is None:
        row=AccountCode(user_id=user.id,purpose=purpose,code_hash=_hash(user.id,purpose,code),expires_at=now+CODE_TTL,attempts=0,sent_at=now)
        db.add(row)
    else:
        row.code_hash=_hash(user.id,purpose,code)
        row.expires_at=now+CODE_TTL
        row.attempts=0
        row.sent_at=now
    db.commit()

def issue_registration_code(db,user):
    _send_code(db,user,'verify')

def _consume(db,user,purpose,code):
    row=db.scalar(select(AccountCode).where(AccountCode.user_id==user.id,AccountCode.purpose==purpose).with_for_update())
    now=datetime.now(timezone.utc)
    if row is None or row.expires_at<now or row.attempts>=5:
        raise HTTPException(status_code=400,detail='Kod geçersiz veya süresi dolmuş.')
    row.attempts+=1
    valid=hmac.compare_digest(row.code_hash,_hash(user.id,purpose,code))
    if not valid:
        db.commit()  # Failed attempts persist, no brute-force via rollback.
        raise HTTPException(status_code=400,detail='Kod geçersiz veya süresi dolmuş.')
    db.delete(row)

@router.post('/send-verification',status_code=202)
def send_verification(payload:EmailRequest,request:Request,db:Session=Depends(get_db)):
    email=str(payload.email).lower()
    enforce_login_limit(db,request,'verify:'+email)
    user=db.scalar(select(User).where(User.email==email,User.is_active.is_(True)))
    if user and not user.email_verified_at:
        _send_code(db,user,'verify')
    return {'message':'Hesap uygunsa doğrulama kodu gönderildi.'}

@router.post('/verify-email')
def verify_email(payload:CodeRequest,request:Request,db:Session=Depends(get_db)):
    email=str(payload.email).lower()
    enforce_login_limit(db,request,'verify-code:'+email)
    user=db.scalar(select(User).where(User.email==email,User.is_active.is_(True)))
    if user is None:
        raise HTTPException(status_code=400,detail='Kod geçersiz veya süresi dolmuş.')
    if user.email_verified_at:
        raise HTTPException(status_code=400,detail='Kod geçersiz veya süresi dolmuş.')
    _consume(db,user,'verify',payload.code)
    user.email_verified_at=datetime.now(timezone.utc)
    db.commit()
    return {'message':'E-posta doğrulandı.'}

@router.post('/forgot-password',status_code=202)
def forgot_password(payload:EmailRequest,request:Request,db:Session=Depends(get_db)):
    email=str(payload.email).lower()
    enforce_login_limit(db,request,'forgot:'+email)
    user=db.scalar(select(User).where(User.email==email,User.is_active.is_(True)))
    if user and user.email_verified_at:
        _send_code(db,user,'reset')
    return {'message':'Hesap uygunsa şifre sıfırlama kodu gönderildi.'}

@router.post('/reset-password')
def reset_password(payload:ResetRequest,request:Request,db:Session=Depends(get_db)):
    email=str(payload.email).lower()
    enforce_login_limit(db,request,'reset-code:'+email)
    user=db.scalar(select(User).where(User.email==email,User.is_active.is_(True),User.email_verified_at.is_not(None)))
    if user is None:
        raise HTTPException(status_code=400,detail='Kod geçersiz veya süresi dolmuş.')
    _consume(db,user,'reset',payload.code)
    user.password_hash=hash_password(payload.new_password)
    user.token_generation+=1
    db.commit()
    return {'message':'Şifre güncellendi. Tüm cihazlardan yeniden giriş yapın.'}

@router.post('/change-password')
def change_password(payload:PasswordChange,current_user:User=Depends(get_current_user),db:Session=Depends(get_db)):
    if not verify_password(payload.current_password,current_user.password_hash):
        raise HTTPException(status_code=400,detail='Mevcut şifre yanlış.')
    if payload.current_password == payload.new_password:
        raise HTTPException(status_code=422,detail='Yeni şifre farklı olmalı.')
    current_user.password_hash=hash_password(payload.new_password)
    current_user.token_generation+=1
    db.commit()
    return {'message':'Şifre değişti. Tüm cihazlardan yeniden giriş yapın.'}

@router.post('/delete')
def delete_account(payload:DeleteAccount,current_user:User=Depends(get_current_user),db:Session=Depends(get_db)):
    if payload.confirmation != 'SİL' or not verify_password(payload.password,current_user.password_hash):
        raise HTTPException(status_code=400,detail='Şifre veya onay ifadesi yanlış.')
    # All user-linked FKs use ON DELETE CASCADE (or SET NULL for acknowledger).
    db.delete(current_user)
    db.commit()
    return {'message':'Hesap ve bağlı kayıtlar silindi.'}
