"""PostgreSQL-backed atomic login throttling; shared across Railway workers.

Counters use hashed IP and IP+email keys. Never trust client-provided X-Forwarded-For
headers in this module; Request.client is the ASGI server's resolved peer.
"""
import hashlib
from datetime import datetime, timedelta, timezone

from fastapi import HTTPException, Request, status
from sqlalchemy import case
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.orm import Session

from app.models.auth_rate_bucket import AuthRateBucket

WINDOW = timedelta(minutes=15)
# IP-wide cap limits email enumeration; pair cap limits guessing one password.
# This is a fixed-window throttle, not a complete bot/DDoS protection system.
LIMITS = (("ip", 120), ("pair", 12))


def enforce_login_limit(db: Session, request: Request, email: str) -> None:
    now = datetime.now(timezone.utc)
    cutoff = now - WINDOW
    ip = request.client.host if request.client else 'unidentified'
    identifiers = {
        'ip': 'ip:' + ip,
        'pair': 'pair:' + ip + ':' + email,
    }
    exceeded = False
    # Deterministic order prevents deadlocks between concurrent requests.
    for scope, limit in LIMITS:
        digest = hashlib.sha256(identifiers[scope].encode('utf-8')).hexdigest()
        insert_stmt = pg_insert(AuthRateBucket).values(
            key_hash=digest, window_started=now, attempt_count=1,
        )
        stmt = insert_stmt.on_conflict_do_update(
            index_elements=[AuthRateBucket.key_hash],
            set_={
                'window_started': case(
                    (AuthRateBucket.window_started <= cutoff, now),
                    else_=AuthRateBucket.window_started,
                ),
                'attempt_count': case(
                    (AuthRateBucket.window_started <= cutoff, 1),
                    else_=AuthRateBucket.attempt_count + 1,
                ),
            },
        ).returning(AuthRateBucket.attempt_count)
        attempts = db.execute(stmt).scalar_one()
        if attempts > limit:
            exceeded = True
    db.commit()  # Counters must persist even when authentication returns 401.
    if exceeded:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail='Çok fazla giriş denemesi. Daha sonra tekrar deneyin.',
            headers={'Retry-After': '900'},
        )
