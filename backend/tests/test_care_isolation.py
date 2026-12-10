"""Mocked authorization regression tests (real PostgreSQL required later)."""
import unittest
from types import SimpleNamespace
from unittest.mock import MagicMock
from uuid import uuid4

from fastapi import HTTPException

from app.api.routes.care import (
    caregiver_requests, patient_checkins, patient_request_action,
)
from app.api.routes.care_dashboard import caregiver_dashboard
from app.api.routes.care_safety import delete_contact
from app.schemas.care import HelpRequestUpdate


class CrossAccountIsolationTests(unittest.TestCase):
    def setUp(self):
        self.patient_id = uuid4()
        self.other_id = uuid4()
        self.user = SimpleNamespace(id=self.other_id)
        self.db = MagicMock()
        self.db.scalar.return_value = None  # No matching ownership/link row.

    def test_unlinked_user_cannot_read_checkins(self):
        with self.assertRaises(HTTPException) as caught:
            patient_checkins(self.patient_id, self.db, self.user)
        self.assertEqual(caught.exception.status_code, 404)

    def test_unlinked_user_cannot_read_help_requests(self):
        with self.assertRaises(HTTPException) as caught:
            caregiver_requests(self.patient_id, self.db, self.user)
        self.assertEqual(caught.exception.status_code, 404)

    def test_unlinked_user_cannot_read_dashboard(self):
        with self.assertRaises(HTTPException) as caught:
            caregiver_dashboard(self.patient_id, self.db, self.user)
        self.assertEqual(caught.exception.status_code, 404)

    def test_user_cannot_close_another_users_help_request(self):
        payload = HelpRequestUpdate(status='resolved')
        with self.assertRaises(HTTPException) as caught:
            patient_request_action(uuid4(), payload, self.db, self.user)
        self.assertEqual(caught.exception.status_code, 404)

    def test_user_cannot_delete_another_users_emergency_contact(self):
        with self.assertRaises(HTTPException) as caught:
            delete_contact(uuid4(), self.db, self.user)
        self.assertEqual(caught.exception.status_code, 404)


if __name__ == '__main__':
    unittest.main()
