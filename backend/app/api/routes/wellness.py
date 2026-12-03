from datetime import date, datetime, time, timedelta, timezone
from typing import TypeVar
from uuid import UUID
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.user import User
from app.models.wellness import ActivityEntry, MealEntry, VitalRecord, WellnessJournal
from app.schemas.wellness import (
    ActivityInput, ActivityOutput, JournalInput, JournalOutput,
    MealInput, MealOutput, VitalInput, VitalOutput, WellnessDayResponse, WellnessHistoryResponse,
)

router = APIRouter(prefix='/wellness', tags=['Wellness'])
ISTANBUL = ZoneInfo('Europe/Istanbul')
M = TypeVar('M', MealEntry, ActivityEntry, WellnessJournal, VitalRecord)


def _range_for(day: date) -> tuple[datetime, datetime]:
    start_local = datetime.combine(day, time.min, tzinfo=ISTANBUL)
    end_local = datetime.combine(day + timedelta(days=1), time.min, tzinfo=ISTANBUL)
    return start_local.astimezone(timezone.utc), end_local.astimezone(timezone.utc)


def _list(db: Session, user_id: UUID, model: type[M], day: date | None) -> list[M]:
    query = select(model).where(model.user_id == user_id)
    if day is not None:
        start, end = _range_for(day)
        query = query.where(model.recorded_at >= start, model.recorded_at < end)
    return list(db.scalars(query.order_by(model.recorded_at.desc(), model.id.desc())).all())


def _owned(db: Session, model: type[M], entry_id: UUID, user_id: UUID) -> M:
    entry = db.scalar(select(model).where(model.id == entry_id, model.user_id == user_id))
    if entry is None:
        raise HTTPException(status_code=404, detail='Record not found')
    return entry


def _create(db: Session, model: type[M], payload, user_id: UUID) -> M:
    entry = model(user_id=user_id, **payload.model_dump())
    db.add(entry)
    db.commit()
    db.refresh(entry)
    return entry


def _replace(db: Session, model: type[M], entry_id: UUID, payload, user_id: UUID) -> M:
    entry = _owned(db, model, entry_id, user_id)
    for key, value in payload.model_dump().items():
        setattr(entry, key, value)
    db.commit()
    db.refresh(entry)
    return entry


def _delete(db: Session, model: type[M], entry_id: UUID, user_id: UUID) -> Response:
    entry = _owned(db, model, entry_id, user_id)
    db.delete(entry)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get('/history', response_model=WellnessHistoryResponse)
def get_wellness_history(
    days: int = Query(default=7, ge=1, le=30),
    end_date: date | None = None,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    # All timestamps are stored with timezone; calendar-day grouping is in Turkey time.
    last_day = end_date or datetime.now(ISTANBUL).date()
    first_day = last_day - timedelta(days=days - 1)
    start_utc = _range_for(first_day)[0]
    end_utc = _range_for(last_day)[1]

    by_date = {}
    for offset in range(days):
        current = first_day + timedelta(days=offset)
        key = current.isoformat()
        by_date[key] = dict(
            date=key, meal_count=0, activity_count=0,
            activity_total_minutes=0, journal_count=0, vital_count=0,
        )

    def records(model):
        return db.scalars(
            select(model).where(
                model.user_id == user.id,
                model.recorded_at >= start_utc,
                model.recorded_at < end_utc,
            )
        ).all()

    for meal in records(MealEntry):
        key = meal.recorded_at.astimezone(ISTANBUL).date().isoformat()
        by_date[key]['meal_count'] += 1
    for activity in records(ActivityEntry):
        key = activity.recorded_at.astimezone(ISTANBUL).date().isoformat()
        by_date[key]['activity_count'] += 1
        by_date[key]['activity_total_minutes'] += activity.duration_minutes
    for journal in records(WellnessJournal):
        key = journal.recorded_at.astimezone(ISTANBUL).date().isoformat()
        by_date[key]['journal_count'] += 1
    for vital in records(VitalRecord):
        key = vital.recorded_at.astimezone(ISTANBUL).date().isoformat()
        by_date[key]['vital_count'] += 1

    return WellnessHistoryResponse(
        start_date=first_day.isoformat(),
        end_date=last_day.isoformat(),
        days=list(reversed(list(by_date.values()))),
    )


@router.get('/day', response_model=WellnessDayResponse)
def get_wellness_day(
    day: date | None = None,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    selected = day or datetime.now(ISTANBUL).date()
    meals = _list(db, user.id, MealEntry, selected)
    activities = _list(db, user.id, ActivityEntry, selected)
    journals = _list(db, user.id, WellnessJournal, selected)
    vitals = _list(db, user.id, VitalRecord, selected)
    return WellnessDayResponse(
        date=selected.isoformat(),
        meals=meals,
        activities=activities,
        journals=journals,
        vitals=vitals,
        activity_total_minutes=sum(a.duration_minutes for a in activities),
    )


@router.get('/meals', response_model=list[MealOutput])
def list_meals(day: date | None = None, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _list(db, user.id, MealEntry, day)


@router.post('/meals', response_model=MealOutput, status_code=201)
def create_meal(payload: MealInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _create(db, MealEntry, payload, user.id)


@router.put('/meals/{entry_id}', response_model=MealOutput)
def update_meal(entry_id: UUID, payload: MealInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _replace(db, MealEntry, entry_id, payload, user.id)


@router.delete('/meals/{entry_id}', status_code=204)
def delete_meal(entry_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _delete(db, MealEntry, entry_id, user.id)


@router.get('/activities', response_model=list[ActivityOutput])
def list_activities(day: date | None = None, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _list(db, user.id, ActivityEntry, day)


@router.post('/activities', response_model=ActivityOutput, status_code=201)
def create_activity(payload: ActivityInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _create(db, ActivityEntry, payload, user.id)


@router.put('/activities/{entry_id}', response_model=ActivityOutput)
def update_activity(entry_id: UUID, payload: ActivityInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _replace(db, ActivityEntry, entry_id, payload, user.id)


@router.delete('/activities/{entry_id}', status_code=204)
def delete_activity(entry_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _delete(db, ActivityEntry, entry_id, user.id)


@router.get('/journals', response_model=list[JournalOutput])
def list_journals(day: date | None = None, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _list(db, user.id, WellnessJournal, day)


@router.post('/journals', response_model=JournalOutput, status_code=201)
def create_journal(payload: JournalInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _create(db, WellnessJournal, payload, user.id)


@router.put('/journals/{entry_id}', response_model=JournalOutput)
def update_journal(entry_id: UUID, payload: JournalInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _replace(db, WellnessJournal, entry_id, payload, user.id)


@router.delete('/journals/{entry_id}', status_code=204)
def delete_journal(entry_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _delete(db, WellnessJournal, entry_id, user.id)


@router.get('/vitals', response_model=list[VitalOutput])
def list_vitals(day: date | None = None, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _list(db, user.id, VitalRecord, day)


@router.post('/vitals', response_model=VitalOutput, status_code=201)
def create_vital(payload: VitalInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _create(db, VitalRecord, payload, user.id)


@router.put('/vitals/{entry_id}', response_model=VitalOutput)
def update_vital(entry_id: UUID, payload: VitalInput, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _replace(db, VitalRecord, entry_id, payload, user.id)


@router.delete('/vitals/{entry_id}', status_code=204)
def delete_vital(entry_id: UUID, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _delete(db, VitalRecord, entry_id, user.id)
