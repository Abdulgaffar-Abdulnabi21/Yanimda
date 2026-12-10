from datetime import date, datetime, time, timedelta
from uuid import UUID
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.user import User
from app.models.water_entry import WaterEntry
from app.schemas.water import (
    WaterEntryCreate,
    WaterEntryResponse,
    TodayWaterResponse,
)

router = APIRouter(
    prefix="/water",
    tags=["water"],
)

ISTANBUL = ZoneInfo("Europe/Istanbul")


@router.get(
    "/today",
    response_model=TodayWaterResponse,
)
def get_today_water(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    today = datetime.now(ISTANBUL).date()

    start = datetime.combine(
        today,
        time.min,
        tzinfo=ISTANBUL,
    )

    end = start + timedelta(days=1)

    entries = list(
        db.scalars(
            select(WaterEntry)
            .where(
                WaterEntry.user_id == current_user.id,
                WaterEntry.logged_at >= start,
                WaterEntry.logged_at < end,
            )
            .order_by(
                WaterEntry.logged_at.desc(),
                WaterEntry.id.desc(),
            )
        ).all()
    )

    total_ml = sum(
        entry.amount_ml for entry in entries
    )

    return TodayWaterResponse(
        date=today,
        total_ml=total_ml,
        entries=entries,
    )


@router.post(
    "",
    response_model=WaterEntryResponse,
    status_code=status.HTTP_201_CREATED,
)
def add_water(
    payload: WaterEntryCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    entry = WaterEntry(
        user_id=current_user.id,
        amount_ml=payload.amount_ml,
        logged_at=datetime.now(ISTANBUL),
    )

    db.add(entry)
    db.commit()
    db.refresh(entry)

    return entry


@router.delete(
    "/{entry_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
def delete_water_entry(
    entry_id: UUID,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    entry = db.scalar(
        select(WaterEntry).where(
            WaterEntry.id == entry_id,
            WaterEntry.user_id == current_user.id,
        )
    )

    if entry is None:
        raise HTTPException(
            status_code=404,
            detail="Water entry not found",
        )

    db.delete(entry)
    db.commit()


from pydantic import BaseModel, Field
from fastapi import Query
from sqlalchemy import func

class WaterPreferences(BaseModel):
    daily_goal_ml: int | None = Field(default=None, ge=200, le=6000)

@router.get('/preferences', response_model=WaterPreferences)
def get_water_preferences(current_user: User = Depends(get_current_user)):
    return WaterPreferences(daily_goal_ml=current_user.water_daily_goal_ml)

@router.put('/preferences', response_model=WaterPreferences)
def set_water_preferences(payload: WaterPreferences, db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    current_user.water_daily_goal_ml = payload.daily_goal_ml
    db.commit()
    return WaterPreferences(daily_goal_ml=current_user.water_daily_goal_ml)

class WaterHistoryDay(BaseModel):
    date: date
    total_ml: int

@router.get('/history', response_model=list[WaterHistoryDay])
def get_water_history(days: int = Query(default=30,ge=1,le=90), db: Session = Depends(get_db), current_user: User = Depends(get_current_user)):
    today = datetime.now(ISTANBUL).date()
    start = datetime.combine(today-timedelta(days=days-1),time.min,tzinfo=ISTANBUL)
    end = datetime.combine(today+timedelta(days=1),time.min,tzinfo=ISTANBUL)
    entries = db.scalars(select(WaterEntry).where(WaterEntry.user_id==current_user.id,WaterEntry.logged_at>=start,WaterEntry.logged_at<end)).all()
    totals = {}
    for entry in entries:
        day = entry.logged_at.astimezone(ISTANBUL).date()
        totals[day] = totals.get(day,0) + entry.amount_ml
    return [WaterHistoryDay(date=(today-timedelta(days=n)),total_ml=totals.get(today-timedelta(days=n),0)) for n in range(days)]
