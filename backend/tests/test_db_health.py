import json
import unittest
from unittest.mock import MagicMock, patch

from fastapi.responses import JSONResponse
from sqlalchemy.exc import SQLAlchemyError

from app.main import app, database_health


class DatabaseHealthTests(unittest.TestCase):

    def test_database_available(self):
        fake_engine = MagicMock()

        with patch("app.main.engine", fake_engine):
            response = database_health()

        self.assertEqual(response, {"status": "ok"})
        fake_engine.connect.return_value.__enter__.return_value.execute.assert_called_once()

    def test_database_unavailable(self):
        fake_engine = MagicMock()
        fake_engine.connect.side_effect = SQLAlchemyError(
            "private_database_details"
        )

        with patch("app.main.engine", fake_engine):
            response = database_health()

        self.assertIsInstance(response, JSONResponse)
        self.assertEqual(response.status_code, 503)

        payload = json.loads(response.body)
        self.assertEqual(payload, {"status": "unavailable"})
        self.assertNotIn("private_database_details", response.body.decode())

    def test_endpoint_not_in_openapi(self):
        schema = app.openapi()
        self.assertNotIn("/db-health", schema["paths"])


if __name__ == "__main__":
    unittest.main()