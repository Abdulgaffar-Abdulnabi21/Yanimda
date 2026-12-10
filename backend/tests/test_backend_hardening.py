"""Regression tests with mocked DB access: no live PostgreSQL or Railway calls."""
import unittest
from datetime import date, time
from types import SimpleNamespace
from unittest.mock import MagicMock, patch
from uuid import uuid4

from fastapi import HTTPException
from sqlalchemy.exc import IntegrityError

from app.api.routes.care_safety import delete_contact, edit_contact
from app.api.routes.today import set_today_medication_action
from app.api.routes.users import register_user
from app.schemas.care_safety import EmergencyContactWrite
from app.schemas.today import TodayMedicationActionRequest
from app.schemas.user import UserCreate


class RegistrationConflictTests(unittest.TestCase):
    def test_concurrent_duplicate_email_returns_409_and_rolls_back(self):
        db = MagicMock()
        db.scalar.return_value = None
        db.commit.side_effect = IntegrityError('INSERT', {}, Exception('unique conflict'))
        payload = UserCreate(full_name='Deneme Kullanıcı', email='example@example.com', password='somepass123')

        with patch('app.api.routes.users.hash_password', return_value='stubbed_hash'):
            with self.assertRaises(HTTPException) as caught:
                register_user(payload, db)

        self.assertEqual(caught.exception.status_code, 409)
        db.rollback.assert_called_once()


class EmergencyContactPrimaryTests(unittest.TestCase):
    def setUp(self):
        self.user = SimpleNamespace(id=uuid4())
        self.primary = SimpleNamespace(id=uuid4(), is_primary=True, name='Kişi 1')
        self.other = SimpleNamespace(id=uuid4(), is_primary=False, name='Kişi 2')
        self.db = MagicMock()

    def test_demoting_primary_promotes_alternative(self):
        self.db.scalar.side_effect = [self.primary, self.other]
        payload = EmergencyContactWrite(name='Kişi Bir', phone='05321112233', is_primary=False)

        updated = edit_contact(self.primary.id, payload, self.db, self.user)

        self.assertIs(updated, self.primary)
        self.assertFalse(self.primary.is_primary)
        self.assertTrue(self.other.is_primary)
        self.db.commit.assert_called_once()

    def test_single_contact_remains_primary(self):
        self.db.scalar.side_effect = [self.primary, None]
        payload = EmergencyContactWrite(name='Kişi Bir', phone='05321112233', is_primary=False)

        updated = edit_contact(self.primary.id, payload, self.db, self.user)

        self.assertTrue(updated.is_primary)
        self.db.commit.assert_called_once()

    def test_deleting_primary_promotes_alternative(self):
        self.db.scalar.side_effect = [self.primary, self.other]

        response = delete_contact(self.primary.id, self.db, self.user)

        self.assertEqual(response.status_code, 204)
        self.assertTrue(self.other.is_primary)
        self.db.delete.assert_called_once_with(self.primary)
        self.db.commit.assert_called_once()


class TodayMedicationRaceTests(unittest.TestCase):
    def test_simultaneous_dose_writes_return_409_not_500(self):
        db = MagicMock()
        schedule = SimpleNamespace(id=uuid4(), is_active=True, time_of_day=time(9, 0), days_of_week=None)
        medication = SimpleNamespace(id=uuid4(), is_active=True, start_date=None, end_date=None)
        user = SimpleNamespace(id=uuid4())
        db.execute.return_value.first.return_value = (schedule, medication)
        db.scalar.return_value = None
        db.commit.side_effect = IntegrityError('INSERT', {}, Exception('unique conflict'))

        payload = TodayMedicationActionRequest(target_date=date(2026, 12, 6), status='taken')
        with self.assertRaises(HTTPException) as caught:
            set_today_medication_action(schedule.id, payload, user, db)

        self.assertEqual(caught.exception.status_code, 409)
        db.rollback.assert_called_once()


if __name__ == '__main__':
    unittest.main()
