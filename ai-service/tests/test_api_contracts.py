def test_nlp_chat_contract(client):
    response = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_123456",
            "message": "عايز مؤتمر تكنولوجيا في القاهرة الأسبوع الجاي بميزانية 500 جنيه",
            "history": [
                {"sender": "USER", "text": "مرحبا"},
                {"sender": "ASSISTANT", "text": "أهلاً بك في سمارت إيفنت!"},
            ],
            "locale": "ar",
        },
    )
    body = response.json()
    assert response.status_code == 200 and body["success"] is True
    data = body["data"]
    assert data["extracted_slots"]["category"] == "Technology"
    assert data["extracted_slots"]["location"] == "Cairo"
    assert data["extracted_slots"]["budget_max"] == 500
    assert data["missing_slots"] == ["format"]
    assert data["is_complete"] is False
    assert data["query_filters"]["category_slug"] == "technology"


def test_recommend_contract(client):
    response = client.post(
        "/internal/v1/recommend/hybrid",
        json={
            "user_id": 42,
            "user_interests": ["Technology", "Artificial Intelligence", "Startups"],
            "user_city": "Cairo",
            "booking_history_categories": ["Technology", "Software"],
            "candidate_events": [
                {
                    "id": 101,
                    "title": "Cairo AI Summit 2026",
                    "description": "Annual conference on AI advancements in MENA.",
                    "category": "Technology",
                    "city": "Cairo",
                    "price": 350.0,
                    "start_date": "2026-11-25T09:00:00Z",
                    "views_count": 1250,
                    "bookings_count": 480,
                    "capacity": 500,
                    "avg_rating": 4.8,
                }
            ],
            "limit": 10,
        },
    )
    body = response.json()
    assert response.status_code == 200 and body["success"] is True
    item = body["data"]["recommendations"][0]
    assert item["event_id"] == 101
    assert 0 <= item["score"] <= 1 and item["reasons"]


def test_unknown_locale_is_rejected(client):
    response = client.post(
        "/internal/v1/nlp/chat", json={"session_id": "s", "message": "hi", "locale": "fr"}
    )
    assert response.status_code == 422
