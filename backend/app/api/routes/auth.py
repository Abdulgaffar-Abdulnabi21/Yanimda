import uuid

from fastapi import APIRouter, Depends, HTTPException, Request, Response, status
from jwt.exceptions import InvalidTokenError
from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.login_rate_limit import enforce_login_limit
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_refresh_token,
    get_token_generation,
    verify_password,
)
from app.db.session import get_db
from app.models.user import User
from app.schemas.auth import LoginRequest, RefreshTokenRequest, TokenResponse
from app.schemas.user import UserRead


router = APIRouter(
    prefix="/auth",
    tags=["Authentication"],
)


@router.post("/login", response_model=TokenResponse)
def login(
    login_data: LoginRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    email = str(login_data.email).lower()
    enforce_login_limit(db, request, email)

    user = db.scalar(
        select(User).where(User.email == email)
    )

    if user is None or not verify_password(
        login_data.password,
        user.password_hash,
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="E-posta veya şifre hatalı.",
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Kullanıcı hesabı aktif değil.",
        )

    if user.email_verification_required and user.email_verified_at is None:
        raise HTTPException(status_code=403,detail='E-posta adresinizi doğrulayın.')

    access_token = create_access_token(str(user.id), user.token_generation)
    refresh_token = create_refresh_token(str(user.id), user.token_generation)

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        token_type="bearer",
    )


@router.get("/me", response_model=UserRead)
def get_me(
    current_user: User = Depends(get_current_user),
):
    return current_user


@router.post("/refresh", response_model=TokenResponse)
def refresh_tokens(
    token_data: RefreshTokenRequest,
    db: Session = Depends(get_db),
):
    try:
        payload = decode_refresh_token(token_data.refresh_token)

        user_id = payload.get("sub")

        if user_id is None:
            raise InvalidTokenError()

        user_uuid = uuid.UUID(str(user_id))
        generation = get_token_generation(payload)

    except (InvalidTokenError, ValueError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Geçersiz veya süresi dolmuş refresh token.",
        )

    user = db.get(User, user_uuid)

    if user is None or not user.is_active or generation != user.token_generation:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token geçersiz veya oturum sona ermiş.",
        )

    new_access_token = create_access_token(str(user.id), user.token_generation)
    new_refresh_token = create_refresh_token(str(user.id), user.token_generation)

    return TokenResponse(
        access_token=new_access_token,
        refresh_token=new_refresh_token,
        token_type="bearer",
    )

@router.post('/logout', status_code=status.HTTP_204_NO_CONTENT)
def logout_on_server(
    token_data: RefreshTokenRequest,
    db: Session = Depends(get_db),
):
    """Revoke all of this account's existing JWTs, including access tokens.

    This intentionally logs the account out on ALL devices. Logout while offline
    is local only until a future online revocation is explicitly performed.
    """
    try:
        payload = decode_refresh_token(token_data.refresh_token)
        user_uuid = uuid.UUID(str(payload['sub']))
        generation = get_token_generation(payload)
    except (InvalidTokenError, ValueError, KeyError):
        raise HTTPException(status_code=401, detail='Geçersiz oturum.')

    # Conditional atomic update stops two concurrent requests from overwriting.
    result = db.execute(
        update(User).where(
            User.id == user_uuid,
            User.is_active.is_(True),
            User.token_generation == generation,
        ).values(token_generation=User.token_generation + 1)
    )
    if result.rowcount != 1:
        db.rollback()
        raise HTTPException(status_code=401, detail='Oturum zaten sona ermiş.')
    db.commit()
    return Response(status_code=204)
