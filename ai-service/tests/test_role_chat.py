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


def test_organizer_logistics_plan_and_status_tracking(client):
    plan_res = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_org_plan",
            "message": "اعمل خطة لوجستيات لفعالية Cairo Tech Summit",
            "history": [],
            "locale": "ar",
            "user_role": "ORGANIZER",
            "role_context": {
                "organizerEvents": [
                    {
                        "id": 12,
                        "title": "Cairo Tech Summit",
                        "capacity": 300,
                        "format": "IN_PERSON",
                        "status": "PUBLISHED",
                    }
                ]
            },
        },
    ).json()["data"]
    assert plan_res["suggested_action"]["type"] == "APPLY_LOGISTICS_PLAN"
    assert plan_res["suggested_action"]["eventId"] == 12
    assert len(plan_res["suggested_action"]["items"]) >= 2

    status_res = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_org_status",
            "message": "إيه أخبار طلبات الأسعار اللي اتعملت؟",
            "history": [],
            "locale": "ar",
            "user_role": "ORGANIZER",
            "role_context": {
                "recentRfqs": [
                    {
                        "id": 44,
                        "title": "نظام صوتيات وميكروفونات",
                        "eventTitle": "Cairo Tech Summit",
                        "status": "OPEN",
                        "quotationsCount": 2,
                    }
                ],
                "recentOrders": [],
            },
        },
    ).json()["data"]
    assert "RFQ #44" in status_res["reply_text"]
    assert "OPEN" in status_res["reply_text"]


def test_platform_faq_questions_answer_directly(client):
    res = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_faq_1",
            "message": "ازاي احجز تذكرة؟",
            "history": [],
            "locale": "ar",
        },
    ).json()["data"]
    assert "QR" in res["reply_text"]
    assert res["is_complete"] is True


def test_current_slots_prevents_stale_history_resurrection(client):
    res = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_chip_remove",
            "message": "عايز مؤتمر تكنولوجيا أونلاين",
            "history": [
                {"sender": "USER", "text": "فعاليات في الإسكندرية"},
                {"sender": "ASSISTANT", "text": "تمام"},
            ],
            "current_slots": {},
            "locale": "ar",
        },
    ).json()["data"]
    assert res["extracted_slots"]["category"] == "Technology"
    assert res["extracted_slots"]["format"] == EventFormat.ONLINE
    assert res["extracted_slots"]["location"] is None


def test_role_assistants_are_flexible_with_accurate_stats(client):
    org_stats = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_org_stats",
            "message": "ملخص الإحصائيات والمبيعات ونسبة الحضور",
            "history": [],
            "locale": "ar",
            "user_role": "ORGANIZER",
            "role_context": {
                "totalEvents": 3,
                "publishedEvents": 2,
                "pendingEvents": 1,
                "ticketsSold": 40,
                "checkedInTickets": 30,
                "attendanceRate": 75,
                "totalRevenue": 12000,
                "openRfqs": 2,
                "eventBreakdown": [
                    {"title": "Cairo Tech", "capacity": 100, "ticketsSold": 40, "revenue": 12000}
                ],
            },
        },
    ).json()["data"]
    assert "75%" in org_stats["reply_text"]
    assert "12,000" in org_stats["reply_text"]
    assert "Cairo Tech" in org_stats["reply_text"]

    vendor_rfqs = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_ven_rfq",
            "message": "عندي كام RFQ متاح؟",
            "history": [],
            "locale": "ar",
            "user_role": "VENDOR",
            "role_context": {
                "companyName": "Delta AV",
                "kycStatus": "VERIFIED",
                "openRfqs": 4,
                "submittedQuotations": 2,
                "pendingQuotations": 1,
                "acceptedQuotations": 1,
                "recentOpenRfqs": [{"id": 9, "title": "PA Sound System", "estimatedBudget": 5000}],
            },
        },
    ).json()["data"]
    assert "4" in vendor_rfqs["reply_text"]
    assert "PA Sound System" in vendor_rfqs["reply_text"]

    admin_pending = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_adm_pending",
            "message": "إيه الطلبات المعلقة؟",
            "history": [],
            "locale": "ar",
            "user_role": "ADMIN",
            "role_context": {
                "pendingEvents": 2,
                "pendingEventTitles": ["AI Expo"],
                "pendingKyc": 1,
                "pendingKycCompanies": ["Nile Stage Co"],
                "openDisputes": 1,
            },
        },
    ).json()["data"]
    assert "AI Expo" in admin_pending["reply_text"]
    assert "Nile Stage Co" in admin_pending["reply_text"]

    attendee_stats = client.post(
        "/internal/v1/nlp/chat",
        json={
            "session_id": "sess_att_stats",
            "message": "إحصائياتي وحجوزاتي",
            "history": [],
            "locale": "ar",
            "user_role": "ATTENDEE",
            "role_context": {
                "confirmedBookings": 2,
                "activeTickets": 3,
                "totalSpent": 750,
                "upcomingEventTitles": ["Cairo Tech Summit"],
            },
        },
    ).json()["data"]
    assert "750" in attendee_stats["reply_text"]
    assert "Cairo Tech Summit" in attendee_stats["reply_text"]
