def test_health_returns_envelope(client):
    response = client.get("/internal/v1/health")
    body = response.json()
    assert response.status_code == 200
    assert body["success"] is True
    assert body["error"] is None
    assert body["data"]["status"] == "ok"
    assert body["data"]["provider"] == "local"


def test_validation_error_uses_envelope(client):
    response = client.post("/internal/v1/nlp/chat", json={"message": ""})
    body = response.json()
    assert response.status_code == 422
    assert body["success"] is False
    assert body["error"]["code"] == "VALIDATION_ERROR"


def test_unexpected_error_does_not_crash(client, monkeypatch):
    def boom(*_args, **_kwargs):
        raise RuntimeError("secret internals")

    monkeypatch.setattr("app.api.v1.logistics.estimate_logistics", boom)
    response = client.post(
        "/internal/v1/logistics/suggest",
        json={
            "event_type": "CONFERENCE",
            "expected_attendees": 100,
            "venue_type": "INDOOR_HALL",
            "estimated_budget": 1000,
        },
    )
    body = response.json()
    assert response.status_code == 200
    assert body["success"] is False
    assert body["error"]["code"] == "INTERNAL_ERROR"
    assert "secret internals" not in response.text
