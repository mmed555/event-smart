import pytest

from app.core.matching.bayesian_rating import bayesian_rating
from app.core.matching.criteria_eval import (
    budget_alignment,
    experience,
    location_proximity,
    service_match,
)
from app.core.matching.matcher import match_vendors
from app.schemas.matching import VendorCandidate, VendorMatchRequest


def _vendor(vendor_id, **kwargs):
    defaults = {
        "company_name": f"Vendor {vendor_id}",
        "city": "Cairo",
        "service_keys": ["AUDIO_SYSTEMS"],
        "verified_kyc": True,
        "avg_rating": 4.5,
        "total_reviews": 20,
        "completed_orders": 10,
        "estimated_base_rate": 5000,
    }
    defaults.update(kwargs)
    return VendorCandidate(id=vendor_id, **defaults)


def _request(vendors, **kwargs):
    params = {
        "rfq_id": 1,
        "required_services": ["AUDIO_SYSTEMS", "LED_SCREENS"],
        "event_city": "Cairo",
        "max_budget": 10_000,
        "candidate_vendors": vendors,
        "locale": "en",
    }
    params.update(kwargs)
    return VendorMatchRequest(**params)


def test_unverified_vendors_are_never_returned():
    result = match_vendors(
        _request([_vendor(1), _vendor(2, verified_kyc=False, avg_rating=5, total_reviews=500)])
    )
    assert [m.vendor_id for m in result] == [1]


def test_vendors_without_any_required_service_are_excluded():
    result = match_vendors(_request([_vendor(1, service_keys=["CATERING"])]))
    assert result == []


def test_ranking_and_ranks_follow_weighted_score():
    strong = _vendor(1, service_keys=["AUDIO_SYSTEMS", "LED_SCREENS"], completed_orders=40)
    weak = _vendor(2, city="Aswan", has_conflicting_bookings=True, estimated_base_rate=50_000)
    result = match_vendors(_request([weak, strong]))
    assert [m.vendor_id for m in result] == [1, 2]
    assert [m.rank for m in result] == [1, 2]
    assert result[0].match_percentage > result[1].match_percentage
    assert 0 <= result[1].match_percentage <= 100


def test_factor_scores_and_reasons_are_explained():
    result = match_vendors(_request([_vendor(1)]))
    factors = result[0].factor_scores
    assert factors.availability == 1.0
    assert factors.location_proximity == 1.0
    assert factors.budget_alignment == 1.0
    assert "Covers 1 of 2 required services" in result[0].reasons
    assert "Available on the event dates" in result[0].reasons


def test_conflicting_bookings_lower_availability_and_explain():
    result = match_vendors(_request([_vendor(1, has_conflicting_bookings=True)]))
    assert result[0].factor_scores.availability == 0.0
    assert "Has conflicting bookings on the event dates" in result[0].reasons


def test_bayesian_rating_penalizes_few_reviews():
    one_review = bayesian_rating(5.0, 1)
    many_reviews = bayesian_rating(4.9, 100)
    assert many_reviews > one_review


def test_criteria_edge_cases():
    assert service_match([], []) == 0.0
    assert service_match(["a", "b"], ["b", "c"]) == pytest.approx(1 / 3)
    assert location_proximity("Giza", "Cairo") == 0.6  # same Greater Cairo region
    assert location_proximity("Aswan", "Cairo") == 0.0
    assert location_proximity("", "Cairo") == 0.0
    assert experience(0) == 0.0
    assert experience(10_000) == 1.0
    assert budget_alignment(None, 0) == 1.0
    assert budget_alignment(None, 100) == 0.5
    assert budget_alignment(200, 100) == 0.5
    assert budget_alignment(50, 100) == 1.0


def test_endpoint_contract(client):
    response = client.post(
        "/internal/v1/rfq/match",
        json={
            "rfq_id": 12,
            "required_services": ["AUDIO_SYSTEMS", "LED_SCREENS", "SECURITY"],
            "event_city": "Cairo",
            "event_dates": {"start": "2026-11-25", "end": "2026-11-26"},
            "max_budget": 80000.0,
            "candidate_vendors": [
                {
                    "id": 5,
                    "company_name": "ProEvent Audio & Visuals",
                    "city": "Cairo",
                    "service_keys": ["AUDIO_SYSTEMS", "LED_SCREENS", "LIGHTING"],
                    "verified_kyc": True,
                    "avg_rating": 4.85,
                    "total_reviews": 38,
                    "completed_orders": 45,
                    "has_conflicting_bookings": False,
                    "estimated_base_rate": 65000.0,
                }
            ],
        },
    )
    body = response.json()
    assert response.status_code == 200 and body["success"] is True
    match = body["data"]["matches"][0]
    assert match["vendor_id"] == 5 and match["rank"] == 1
    assert set(match["factor_scores"]) == {
        "service_match",
        "availability",
        "rating_score",
        "location_proximity",
        "experience",
        "budget_alignment",
    }


def test_endpoint_requires_required_services(client):
    response = client.post(
        "/internal/v1/rfq/match",
        json={"rfq_id": 1, "required_services": [], "candidate_vendors": []},
    )
    assert response.status_code == 422
