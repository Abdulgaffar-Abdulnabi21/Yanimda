"""Authentication security regressions, with DB replaced by mocks.

Run after 'pip install -r requirements.txt' in backend venv:
    python -m unittest discover -s tests -v
"""
import unittest
from types import SimpleNamespace
from unittest.mock import MagicMock, patch
from uuid import uuid4

from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials
from starlette.requests import Request
from app.api.login_rate_limit import enforce_login_limit
from jwt.exceptions import InvalidTokenError

from app.api.deps import get_current_user
from app.api.routes.auth import logout_on_server, refresh_tokens
from app.core.security import (
    create_refresh_token,
    decode_refresh_token,
    get_token_generation,
)
from app.schemas.auth import RefreshTokenRequest


class TokenGenerationTests(unittest.TestCase):
    def test_refresh_tokens_do_not_repeat_in_same_second(self):
        uid = str(uuid4())
        first = create_refresh_token(uid, 0)
        second = create_refresh_token(uid, 0)
        self.assertNotEqual(first, second)
        self.assertEqual(decode_refresh_token(first)['sub'], uid)
        self.assertEqual(decode_refresh_token(second)['ver'], 0)

    def test_legacy_tokens_are_generation_zero(self):
        self.assertEqual(get_token_generation({'sub': 'any'}), 0)
        self.assertEqual(get_token_generation({'ver': 5}), 5)
        with self.assertRaises(InvalidTokenError):
            get_token_generation({'ver': '1'})

    def test_stale_access_token_rejected(self):
        user = SimpleNamespace(id=uuid4(), token_generation=2, is_active=True)
        db = MagicMock()
        db.scalar.return_value = user
        credentials = HTTPAuthorizationCredentials(scheme='Bearer', credentials='stub')
        with patch('app.api.deps.decode_access_token', return_value={
            'sub': str(user.id), 'ver': 1, 'type': 'access'
        }):
            with self.assertRaises(HTTPException) as caught:
                get_current_user(credentials, db)
        self.assertEqual(caught.exception.status_code, 401)

    def test_refresh_from_old_generation_rejected(self):
        user = SimpleNamespace(id=uuid4(), token_generation=2, is_active=True)
        db = MagicMock()
        db.get.return_value = user
        token = RefreshTokenRequest(refresh_token='stub')
        with patch('app.api.routes.auth.decode_refresh_token', return_value={
            'sub': str(user.id), 'ver': 1, 'type': 'refresh'
        }):
            with self.assertRaises(HTTPException) as caught:
                refresh_tokens(token, db)
        self.assertEqual(caught.exception.status_code, 401)

    def test_logout_updates_generation_atomically(self):
        user_id = uuid4()
        db = MagicMock()
        db.execute.return_value.rowcount = 1
        token = RefreshTokenRequest(refresh_token='stub')
        with patch('app.api.routes.auth.decode_refresh_token', return_value={
            'sub': str(user_id), 'ver': 0, 'type': 'refresh'
        }):
            response = logout_on_server(token, db)
        self.assertEqual(response.status_code, 204)
        db.execute.assert_called_once()
        db.commit.assert_called_once()

    def test_replayed_logout_is_unauthorized(self):
        db = MagicMock()
        db.execute.return_value.rowcount = 0
        token = RefreshTokenRequest(refresh_token='stub')
        with patch('app.api.routes.auth.decode_refresh_token', return_value={
            'sub': str(uuid4()), 'ver': 0, 'type': 'refresh'
        }):
            with self.assertRaises(HTTPException) as caught:
                logout_on_server(token, db)
        self.assertEqual(caught.exception.status_code, 401)
        db.rollback.assert_called_once()


class LoginThrottleTests(unittest.TestCase):
    def setUp(self):
        self.request = Request({
            'type': 'http', 'method': 'POST', 'path': '/auth/login',
            'headers': [], 'client': ('192.0.2.8', 4567),
        })
        self.db = MagicMock()

    def test_normal_attempt_is_allowed_and_counters_committed(self):
        self.db.execute.return_value.scalar_one.side_effect = [1, 1]
        enforce_login_limit(self.db, self.request, 'user@example.com')
        self.assertEqual(self.db.execute.call_count, 2)
        self.db.commit.assert_called_once()

    def test_too_many_attempts_returns_429_after_committing(self):
        self.db.execute.return_value.scalar_one.side_effect = [121, 13]
        with self.assertRaises(HTTPException) as caught:
            enforce_login_limit(self.db, self.request, 'user@example.com')
        self.assertEqual(caught.exception.status_code, 429)
        self.assertEqual(caught.exception.headers['Retry-After'], '900')
        self.db.commit.assert_called_once()


if __name__ == '__main__':
    unittest.main()
