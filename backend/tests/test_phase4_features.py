"""Phase-4 regressions. unittest discover -s tests -v; requires backend dependencies.
These tests use mocks and do NOT access Railway or any real account.
"""
import unittest
from datetime import date, datetime, time, timezone
from types import SimpleNamespace
from unittest.mock import MagicMock, patch
from uuid import uuid4
from fastapi import HTTPException
from pydantic import ValidationError

from app.api.routes.today import set_today_medication_action
from app.api.tasks import task_today_action
from app.api.water import set_water_preferences, WaterPreferences
from app.api.routes.account import _consume, DeleteAccount, delete_account
from app.schemas.today import TodayMedicationActionRequest
from app.schemas.task import TaskActionRequest
from app.schemas.appointment import AppointmentUpdate
from app.schemas.medication import MedicationCreate

class Phase4FeatureTests(unittest.TestCase):
    def test_medication_create_requires_dose_start_date_and_good_name(self):
        with self.assertRaises(ValidationError):
            MedicationCreate(name='h',dosage='x',start_date=None)
        medication=MedicationCreate(name='Parol',dosage='1 tablet',start_date=date(2026,12,10))
        self.assertEqual(medication.name,'Parol')

    def test_appointment_not_attended_status_is_accepted(self):
        self.assertEqual(AppointmentUpdate(status='not_attended').status,'not_attended')

    def test_marked_medication_cannot_switch_without_undo(self):
        db=MagicMock()
        schedule=SimpleNamespace(id=uuid4(),is_active=True,time_of_day=time(9),days_of_week=None)
        medication=SimpleNamespace(id=uuid4(),is_active=True,start_date=None,end_date=None)
        log=SimpleNamespace(status='taken')
        db.execute.return_value.first.return_value=(schedule,medication)
        db.scalar.return_value=log
        user=SimpleNamespace(id=uuid4())
        request=TodayMedicationActionRequest(status='skipped',target_date=date(2026,12,10))
        with self.assertRaises(HTTPException) as caught:
            set_today_medication_action(schedule.id,request,user,db)
        self.assertEqual(caught.exception.status_code,409)
        db.commit.assert_not_called()

    def test_task_cannot_switch_from_completed_to_skipped_without_undo(self):
        db=MagicMock()
        task=SimpleNamespace(id=uuid4(),is_active=True,start_date=None,end_date=None,days_of_week=None)
        log=SimpleNamespace(status='completed')
        db.scalar.side_effect=[task,log]
        user=SimpleNamespace(id=uuid4())
        with self.assertRaises(HTTPException) as caught:
            task_today_action(task.id,TaskActionRequest(status='skipped'),db,user)
        self.assertEqual(caught.exception.status_code,409)
        db.commit.assert_not_called()

    def test_water_goal_is_saved_to_owned_user(self):
        db=MagicMock();user=SimpleNamespace(water_daily_goal_ml=None)
        result=set_water_preferences(WaterPreferences(daily_goal_ml=1800),db,user)
        self.assertEqual(result.daily_goal_ml,1800)
        self.assertEqual(user.water_daily_goal_ml,1800)
        db.commit.assert_called_once()

    def test_wrong_verification_code_increments_attempt_counter(self):
        db=MagicMock()
        row=SimpleNamespace(expires_at=datetime.now(timezone.utc).replace(year=2099),attempts=0,code_hash='x'*64)
        db.scalar.return_value=row
        user=SimpleNamespace(id=uuid4())
        with self.assertRaises(HTTPException) as caught:
            _consume(db,user,'verify','12345678')
        self.assertEqual(caught.exception.status_code,400)
        self.assertEqual(row.attempts,1)
        db.commit.assert_called_once()

    def test_account_deletion_requires_password_and_confirmation(self):
        db=MagicMock();user=SimpleNamespace(id=uuid4(),password_hash='fake')
        with patch('app.api.routes.account.verify_password',return_value=False):
            with self.assertRaises(HTTPException):
                delete_account(DeleteAccount(password='wrong',confirmation='SİL'),user,db)
        db.delete.assert_not_called()
        db.commit.assert_not_called()

if __name__=='__main__': unittest.main()
