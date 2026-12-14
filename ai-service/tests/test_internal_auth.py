from fastapi.testclient import TestClient

from app.config import Settings, get_settings
from app.main import app


def test_internal_key_required_when_configured():
    protected_settings = Settings(
        ai_provider="local",
        ai_internal_key="super-secret-internal-key",
        gemini_api_key=None,
        _env_file=None,
    )
    app.dependency_overrides[get_settings] = lambda: protected_settings
    try:
        with TestClient(app, raise_server_exceptions=False) as client:
            # Health endpoint remains open without key
            health_res = client.get("/internal/v1/health")
            assert health_res.status_code == 200

            payload = {
                "session_id": "sess_auth_test",
                "message": "Tech event in Cairo",
                "history": [],
                "locale": "en",
            }

            # Missing header -> 401
            missing_res = client.post("/internal/v1/nlp/chat", json=payload)
            assert missing_res.status_code == 401

            # Wrong header -> 401
            wrong_res = client.post(
                "/internal/v1/nlp/chat",
                headers={"X-Internal-Key": "wrong-key"},
                json=payload,
            )
            assert wrong_res.status_code == 401

            # Matching header -> 200
            ok_res = client.post(
                "/internal/v1/nlp/chat",
                headers={"X-Internal-Key": "super-secret-internal-key"},
                json=payload,
            )
            assert ok_res.status_code == 200
            assert ok_res.json()["success"] is True
    finally:
        app.dependency_overrides.clear()
