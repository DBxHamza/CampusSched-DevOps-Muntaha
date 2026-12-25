import os

import pytest

BASE = os.environ.get("BASE_URL", "http://localhost").rstrip("/")
EMAIL = os.environ.get("TEST_EMAIL", "")
PASSWORD = os.environ.get("TEST_PASSWORD", "")
needs_login = pytest.mark.skipif(not (EMAIL and PASSWORD), reason="TEST_EMAIL and TEST_PASSWORD not set")
