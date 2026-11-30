from datetime import UTC, datetime

import pytest
from fastapi.testclient import TestClient

from app.config import Settings, get_settings
from app.main import app

# Wednesday 2026-11-25, noon UTC (fixed so relative-date tests are deterministic)
FIXED_NOW = datetime(2026, 11, 25, 12, 0, tzinfo=UTC)


@pytest.fixture
def now() -> datetime:
    return FIXED_NOW


@pytest.fixture
def local_settings() -> Settings:
    return Settings(ai_provider="local", gemini_api_key=None, _env_file=None)


@pytest.fixture
def client(local_settings: Settings):
    app.dependency_overrides[get_settings] = lambda: local_settings
    with TestClient(app, raise_server_exceptions=False) as test_client:
        yield test_client
    app.dependency_overrides.clear()
