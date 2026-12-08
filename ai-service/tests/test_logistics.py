from app.core.logistics.rules_engine import estimate_logistics, is_outdoor, resolve_profile
from app.schemas.logistics import LogisticsRequest


def _plan(**kwargs):
    params = {
        "event_type": "CONFERENCE",
        "expected_attendees": 500,
        "venue_type": "INDOOR_HALL",
        "estimated_budget": 500_000,
        "duration_days": 2,
        "locale": "en",
    }
    params.update(kwargs)
    return estimate_logistics(LogisticsRequest(**params))


def _item(plan, name_part):
    return next(item for item in plan.requirements if name_part in item.item_name)


def test_security_and_gate_ratios_for_500_indoor():
    plan = _plan()
    assert _item(plan, "Security and crowd").quantity == 7  # ceil(500 / 80)
    assert _item(plan, "QR entry scanners").quantity == 4  # ceil(500 / 150)
    assert _item(plan, "Security and crowd").priority == "MANDATORY"


def test_outdoor_uses_more_guards():
    indoor = _item(_plan(), "Security and crowd").quantity
    outdoor = _item(_plan(venue_type="OUTDOOR_STAGE"), "Security and crowd").quantity
    assert outdoor == 10  # ceil(500 / 50)
    assert outdoor > indoor


def test_per_day_items_scale_with_duration():
    one_day = _item(_plan(duration_days=1), "Security and crowd").estimated_cost_range
    two_days = _item(_plan(duration_days=2), "Security and crowd").estimated_cost_range
    assert two_days.min == one_day.min * 2


def test_summary_totals_and_budget_flag():
    plan = _plan(estimated_budget=1)
    summary = plan.event_summary
    assert summary.capacity == 500
    assert summary.type == "CONFERENCE"
    assert summary.total_cost_range.min == sum(
        i.estimated_cost_range.min for i in plan.requirements
    )
    assert (
        summary.total_cost_range.min <= summary.total_estimated_cost <= summary.total_cost_range.max
    )
    assert summary.within_budget is False
    assert _plan(estimated_budget=10_000_000).event_summary.within_budget is True


def test_event_type_profiles_change_priorities():
    assert resolve_profile("Technology Conference").key == "CONFERENCE"
    assert resolve_profile("حفل موسيقي").key == "CONCERT"
    assert resolve_profile("something else").key == "GENERIC"
    concert = _plan(event_type="Concert")
    assert _item(concert, "Stage lighting").priority == "MANDATORY"
    assert all("Coffee" not in item.item_name for item in concert.requirements)


def test_arabic_locale_and_service_keys():
    plan = _plan(locale="ar")
    assert any("طاقم أمن" in item.item_name for item in plan.requirements)
    assert {"AUDIO_SYSTEMS", "LED_SCREENS", "SECURITY"} <= {
        i.service_key for i in plan.requirements
    }


def test_tiny_event_has_minimums():
    plan = _plan(expected_attendees=10, event_type="Workshop")
    assert _item(plan, "Security and crowd").quantity == 2
    assert all(item.quantity > 0 for item in plan.requirements)
    assert is_outdoor("ملعب مفتوح") is True
    assert is_outdoor("INDOOR_HALL") is False


def test_endpoint_contract(client):
    response = client.post(
        "/internal/v1/logistics/suggest",
        json={
            "event_type": "CONFERENCE",
            "expected_attendees": 500,
            "venue_type": "INDOOR_HALL",
            "estimated_budget": 150000.0,
            "duration_days": 2,
            "locale": "ar",
        },
    )
    body = response.json()
    assert response.status_code == 200 and body["success"] is True
    assert body["data"]["event_summary"]["capacity"] == 500
    assert body["data"]["requirements"][0]["estimated_cost_range"]["min"] > 0


def test_endpoint_rejects_invalid_attendees(client):
    response = client.post(
        "/internal/v1/logistics/suggest",
        json={
            "event_type": "CONFERENCE",
            "expected_attendees": 0,
            "venue_type": "INDOOR_HALL",
            "estimated_budget": 1,
        },
    )
    assert response.status_code == 422
