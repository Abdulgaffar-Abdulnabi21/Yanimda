"""Permission-filtered, read-only caregiver dashboard.

No data is exposed merely because a caregiver knows a patient UUID. Each request
re-reads the current CareLink and every data category is gated by consent.
"""
from datetime import datetime, timedelta, timezone
from uuid import UUID
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.appointment import Appointment
from app.models.care import CareCheckin, CareHelpRequest, CareLink
from app.models.medication import Medication
from app.models.medication_schedule import MedicationSchedule
from app.models.task import Task
from app.models.task_log import TaskLog
from app.models.user import User
from app.models.water_entry import WaterEntry
from app.models.wellness import ActivityEntry, MealEntry, VitalRecord, WellnessJournal
from app.schemas.care import CarePermissions
from app.schemas.care_dashboard import CareDashboardRead

router = APIRouter(prefix='/care', tags=['Care & Safety'])
LOCAL_TZ = ZoneInfo('Europe/Istanbul')


def _day_window():
    now = datetime.now(timezone.utc)
    today = now.astimezone(LOCAL_TZ).date()
    start = datetime(today.year, today.month, today.day, tzinfo=LOCAL_TZ).astimezone(timezone.utc)
    end_local = today + timedelta(days=1)
    end = datetime(end_local.year, end_local.month, end_local.day, tzinfo=LOCAL_TZ).astimezone(timezone.utc)
    return now, today, start, end


def _today_task(task: Task, today) -> bool:
    if not task.is_active:
        return False
    if task.start_date and today < task.start_date:
        return False
    if task.end_date and today > task.end_date:
        return False
    return task.days_of_week is None or today.weekday() in task.days_of_week


def _today_medication(med: Medication, today) -> bool:
    if not med.is_active:
        return False
    if med.start_date and today < med.start_date:
        return False
    return not med.end_date or today <= med.end_date


@router.get('/assigned/{patient_id}/dashboard', response_model=CareDashboardRead)
def caregiver_dashboard(
    patient_id: UUID,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    link = db.scalar(select(CareLink).where(
        CareLink.patient_id == patient_id, CareLink.caregiver_id == user.id
    ))
    if link is None:
        raise HTTPException(status_code=404, detail='Yakın bağlantısı bulunamadı.')
    patient = db.get(User, patient_id)
    if patient is None or not patient.is_active:
        raise HTTPException(status_code=404, detail='Takip edilen kullanıcı bulunamadı.')

    # Re-validation also supplies safe defaults for old invitations/links.
    permissions = CarePermissions.model_validate(link.permissions)
    now, today, day_start, day_end = _day_window()
    result = {
        'patient_id': patient.id,
        'patient_name': patient.full_name,
        'as_of': now,
        'day': today,
        'permissions': permissions,
        'checkin': None,
        'requests': [],
        'medications': None,
        'tasks': None,
        'appointments': None,
        'water': None,
        'wellness': None,
        'measurements': None,
    }

    if permissions.checkins:
        entry = db.scalar(select(CareCheckin).where(
            CareCheckin.patient_id == patient_id
        ).order_by(CareCheckin.created_at.desc(), CareCheckin.id.desc()).limit(1))
        if entry:
            result['checkin'] = {
                'status': entry.status, 'note': entry.note,
                'created_at': entry.created_at,
            }

    # Help requests are operational safety messages, visible only while linked,
    # matching the prior /care/assigned/{patient_id}/requests endpoint.
    requests = db.scalars(select(CareHelpRequest).where(
        CareHelpRequest.patient_id == patient_id
    ).order_by(CareHelpRequest.created_at.desc()).limit(30)).all()
    result['requests'] = [{
        'id': entry.id, 'kind': entry.kind, 'note': entry.note,
        'status': entry.status, 'acknowledged_by': entry.acknowledged_by,
        'created_at': entry.created_at,
    } for entry in requests]

    if permissions.medications:
        medications = db.scalars(select(Medication).where(
            Medication.user_id == patient_id, Medication.is_active.is_(True)
        ).order_by(Medication.name).limit(100)).all()
        valid_meds = [med for med in medications if _today_medication(med, today)]
        ids = [med.id for med in valid_meds]
        schedules = db.scalars(select(MedicationSchedule).where(
            MedicationSchedule.medication_id.in_(ids),
            MedicationSchedule.is_active.is_(True),
        )).all() if ids else []
        med_lookup = {med.id: med for med in valid_meds}
        result['medications'] = sorted([{
            'name': med_lookup[schedule.medication_id].name,
            'dosage': med_lookup[schedule.medication_id].dosage,
            'time': schedule.time_of_day.strftime('%H:%M'),
            'status': 'planned',  # Not a medication-intake claim.
        } for schedule in schedules
            if schedule.days_of_week is None or today.weekday() in schedule.days_of_week
        ], key=lambda item: item['time'])[:50]

    if permissions.tasks:
        tasks = db.scalars(select(Task).where(
            Task.user_id == patient_id, Task.is_active.is_(True)
        ).order_by(Task.created_at.desc()).limit(150)).all()
        active = [task for task in tasks if _today_task(task, today)]
        ids = [task.id for task in active]
        logs = db.scalars(select(TaskLog).where(
            TaskLog.user_id == patient_id, TaskLog.task_id.in_(ids),
            TaskLog.target_date == today,
        )).all() if ids else []
        states = {log.task_id: log.status for log in logs}
        result['tasks'] = [{
            'title': task.title,
            'time': task.time_of_day.strftime('%H:%M') if task.time_of_day else None,
            'status': states.get(task.id, 'pending'),
        } for task in sorted(active, key=lambda task: task.time_of_day.strftime('%H:%M') if task.time_of_day else '99:99')[:60]]

    if permissions.appointments:
        rows = db.scalars(select(Appointment).where(
            Appointment.user_id == patient_id,
            Appointment.appointment_at >= now,
            Appointment.status != 'cancelled',
        ).order_by(Appointment.appointment_at.asc()).limit(15)).all()
        result['appointments'] = [{
            'title': entry.title, 'appointment_at': entry.appointment_at,
            'hospital_name': entry.hospital_name,
            'department': entry.department,
        } for entry in rows]

    if permissions.water:
        rows = db.scalars(select(WaterEntry).where(
            WaterEntry.user_id == patient_id,
            WaterEntry.logged_at >= day_start,
            WaterEntry.logged_at < day_end,
        )).all()
        result['water'] = {'total_ml': sum(row.amount_ml for row in rows)}

    if permissions.wellness:
        meals = db.scalars(select(MealEntry).where(
            MealEntry.user_id == patient_id,
            MealEntry.recorded_at >= day_start,
            MealEntry.recorded_at < day_end,
        ).limit(100)).all()
        activities = db.scalars(select(ActivityEntry).where(
            ActivityEntry.user_id == patient_id,
            ActivityEntry.recorded_at >= day_start,
            ActivityEntry.recorded_at < day_end,
        ).limit(100)).all()
        journals = db.scalars(select(WellnessJournal).where(
            WellnessJournal.user_id == patient_id,
            WellnessJournal.recorded_at >= day_start,
            WellnessJournal.recorded_at < day_end,
        ).order_by(WellnessJournal.recorded_at.desc()).limit(25)).all()
        result['wellness'] = {
            'meal_count': len(meals),
            'activity_count': len(activities),
            'activity_minutes': sum(a.duration_minutes for a in activities),
            'journal_count': len(journals),
            'latest_mood': journals[0].mood if journals else None,
        }

    if permissions.measurements:
        vitals = db.scalars(select(VitalRecord).where(
            VitalRecord.user_id == patient_id,
        ).order_by(VitalRecord.recorded_at.desc()).limit(5)).all()
        result['measurements'] = [{
            'recorded_at': row.recorded_at,
            'systolic': row.systolic, 'diastolic': row.diastolic,
            'pulse': row.pulse,
            'weight_kg': float(row.weight_kg) if row.weight_kg is not None else None,
        } for row in vitals]

    return result
