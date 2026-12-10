from datetime import date, datetime
from uuid import UUID
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.task import Task
from app.models.task_log import TaskLog
from app.models.user import User
from app.schemas.task import (
    TaskActionRequest,
    TaskCreate,
    TaskResponse,
    TaskUpdate,
    TodayTaskResponse,
)

router = APIRouter(
    prefix="/tasks",
    tags=["tasks"],
)

ISTANBUL = ZoneInfo("Europe/Istanbul")


def _task_is_for_date(
    task: Task,
    target_date: date,
) -> bool:
    if not task.is_active:
        return False

    if (
        task.start_date is not None
        and target_date < task.start_date
    ):
        return False

    if (
        task.end_date is not None
        and target_date > task.end_date
    ):
        return False

    if (
        task.days_of_week is not None
        and target_date.weekday()
        not in task.days_of_week
    ):
        return False

    return True


@router.get(
    "",
    response_model=list[TaskResponse],
)
def list_tasks(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    result = db.execute(
        select(Task)
        .where(Task.user_id == current_user.id)
        .order_by(
            Task.is_active.desc(),
            Task.time_of_day.asc(),
            Task.created_at.desc(),
        )
    )

    return list(result.scalars().all())


@router.post(
    "",
    response_model=TaskResponse,
    status_code=status.HTTP_201_CREATED,
)
def create_task(
    payload: TaskCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if (
        payload.start_date is not None
        and payload.end_date is not None
        and payload.end_date < payload.start_date
    ):
        raise HTTPException(
            status_code=422,
            detail="end_date cannot be before start_date",
        )

    if payload.days_of_week is not None:
        if any(
            day < 0 or day > 6
            for day in payload.days_of_week
        ):
            raise HTTPException(
                status_code=422,
                detail="days_of_week values must be between 0 and 6",
            )

    task = Task(
        user_id=current_user.id,
        title=payload.title,
        description=payload.description,
        time_of_day=payload.time_of_day,
        start_date=payload.start_date,
        end_date=payload.end_date,
        days_of_week=payload.days_of_week,
    )

    db.add(task)
    db.commit()
    db.refresh(task)

    return task


@router.put(
    "/{task_id}",
    response_model=TaskResponse,
)
def update_task(
    task_id: UUID,
    payload: TaskUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    task = db.scalar(
        select(Task).where(
            Task.id == task_id,
            Task.user_id == current_user.id,
        )
    )

    if task is None:
        raise HTTPException(
            status_code=404,
            detail="Task not found",
        )

    if (
        payload.start_date is not None
        and payload.end_date is not None
        and payload.end_date < payload.start_date
    ):
        raise HTTPException(
            status_code=422,
            detail="end_date cannot be before start_date",
        )

    if payload.days_of_week is not None:
        if any(
            day < 0 or day > 6
            for day in payload.days_of_week
        ):
            raise HTTPException(
                status_code=422,
                detail="days_of_week values must be between 0 and 6",
            )

    task.title = payload.title
    task.description = payload.description
    task.time_of_day = payload.time_of_day
    task.start_date = payload.start_date
    task.end_date = payload.end_date
    task.days_of_week = payload.days_of_week
    task.is_active = payload.is_active

    db.commit()
    db.refresh(task)

    return task


@router.delete(
    "/{task_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
def deactivate_task(
    task_id: UUID,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    task = db.scalar(
        select(Task).where(
            Task.id == task_id,
            Task.user_id == current_user.id,
        )
    )

    if task is None:
        raise HTTPException(
            status_code=404,
            detail="Task not found",
        )

    task.is_active = False

    db.commit()


@router.get(
    "/today",
    response_model=list[TodayTaskResponse],
)
def today_tasks(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    today = datetime.now(ISTANBUL).date()

    tasks = list(
        db.scalars(
            select(Task).where(
                Task.user_id == current_user.id,
                Task.is_active.is_(True),
            )
        ).all()
    )

    result: list[TodayTaskResponse] = []

    for task in tasks:
        if not _task_is_for_date(
            task,
            today,
        ):
            continue

        log = db.scalar(
            select(TaskLog).where(
                TaskLog.task_id == task.id,
                TaskLog.target_date == today,
            )
        )

        result.append(
            TodayTaskResponse(
                task_id=task.id,
                title=task.title,
                description=task.description,
                time_of_day=task.time_of_day,
                log_id=log.id if log else None,
                status=(
                    log.status
                    if log
                    else "pending"
                ),
                action_at=(
                    log.action_at
                    if log
                    else None
                ),
                note=(
                    log.note
                    if log
                    else None
                ),
            )
        )

    result.sort(
        key=lambda item: (
            item.time_of_day is None,
            item.time_of_day,
        )
    )

    return result


@router.post(
    "/{task_id}/today/action",
    response_model=TodayTaskResponse,
)
def task_today_action(
    task_id: UUID,
    payload: TaskActionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if payload.status not in {
        "completed",
        "skipped",
        "pending",
    }:
        raise HTTPException(
            status_code=422,
            detail="status must be completed or skipped",
        )

    task = db.scalar(
        select(Task).where(
            Task.id == task_id,
            Task.user_id == current_user.id,
        )
    )

    if task is None:
        raise HTTPException(
            status_code=404,
            detail="Task not found",
        )

    now = datetime.now(ISTANBUL)
    today = now.date()

    if not _task_is_for_date(
        task,
        today,
    ):
        raise HTTPException(
            status_code=400,
            detail="Task is not scheduled for today",
        )

    log = db.scalar(
        select(TaskLog).where(
            TaskLog.task_id == task.id,
            TaskLog.target_date == today,
        )
    )

    if log is None:
        if payload.status == 'pending':
            raise HTTPException(status_code=409, detail='Geri alınacak görev kaydı bulunamadı.')
        log = TaskLog(
            user_id=current_user.id,
            task_id=task.id,
            target_date=today,
            status=payload.status,
            action_at=now,
            note=payload.note,
        )

        db.add(log)
    else:
        if log.status != 'pending' and payload.status != 'pending':
            raise HTTPException(status_code=409, detail='Görev zaten işaretlendi. Önce geri alın.')
        log.status = payload.status
        log.action_at = None if payload.status == "pending" else now
        log.note = payload.note

    db.commit()
    db.refresh(log)

    return TodayTaskResponse(
        task_id=task.id,
        title=task.title,
        description=task.description,
        time_of_day=task.time_of_day,
        log_id=log.id,
        status=log.status,
        action_at=log.action_at,
        note=log.note,
    )