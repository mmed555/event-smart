from app.constants import EventFormat


def test_format_colloquial_arabic_variants(client):
    res_onsite = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_fmt_1",
            "message": "من المقر",
            "history": [],
            "locale": "ar",
        },
    )
    assert res_onsite.status_code == 200
    assert res_onsite.json()["data"]["extracted_slots"]["format"] == EventFormat.IN_PERSON

    res_online = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_fmt_2",
            "message": "اون لاين",
            "history": [],
            "locale": "ar",
        },
    )
    assert res_online.status_code == 200
    assert res_online.json()["data"]["extracted_slots"]["format"] == EventFormat.ONLINE


def test_anti_loop_does_not_repeat_same_question(client):
    first = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_loop_1",
            "message": "رياضة",
            "history": [],
            "locale": "ar",
        },
    ).json()["data"]
    first_reply = first["reply_text"]

    second = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_loop_1",
            "message": "مش متأكد لسه",
            "history": [
                {"sender": "USER", "text": "رياضة"},
                {"sender": "ASSISTANT", "text": first_reply},
            ],
            "locale": "ar",
        },
    ).json()["data"]
    assert second["reply_text"] != first_reply


def test_role_aware_organizer_vendor_admin_replies(client):
    org_res = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_org_1",
            "message": "قولي ايه الفعالية اللي شغالة",
            "history": [],
            "locale": "ar",
            "user_role": "ORGANIZER",
            "role_context": {
                "totalEvents": 2,
                "pendingEvents": 0,
                "activeEventTitles": ["Cairo Tech Summit Demo 2026"],
                "ticketsSold": 1,
                "totalRevenue": 250,
                "openRfqs": 0,
            },
        },
    ).json()["data"]
    assert "Cairo Tech Summit Demo 2026" in org_res["reply_text"]
    assert "250" in org_res["reply_text"]
    assert org_res["missing_slots"] == []

    vendor_res = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_ven_1",
            "message": "What can you do?",
            "history": [],
            "locale": "ar",
            "user_role": "VENDOR",
        },
    ).json()["data"]
    assert "Vendor" in vendor_res["reply_text"]

    admin_res = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_adm_1",
            "message": "ملخص المنصة",
            "history": [],
            "locale": "en",
            "user_role": "ADMIN",
            "role_context": {
                "totalUsers": 7,
                "totalEvents": 2,
                "publishedEvents": 1,
                "pendingEvents": 0,
                "pendingKyc": 1,
                "openDisputes": 0,
                "ticketsSold": 1,
            },
        },
    ).json()["data"]
    assert "المستخدمون: 7" in admin_res["reply_text"]
